# HomeDice — estudo comparativo e backlog do criador de mapas

**Data do estudo:** 9 de dezembro de 2026
**Escopo:** editor de mapas do HomeDice, comparado principalmente com QuestWick Cartographer e DungeonFog.
**Objetivo:** usar padrões de fluxo, ferramentas e recursos que sejam úteis como inspiração de produto; não copiar arte, identidade visual, código ou interface pixel a pixel.

## Como ler este documento

- **[feito]** já existe algo funcional no código atual.
- **[parcial]** há uma primeira versão, mas falta cobertura, ergonomia ou integração.
- **[falta]** não foi encontrado no editor analisado.
- **P0** fundamento/risco ou ganho grande imediato; **P1** fluxo principal; **P2** edição avançada; **P3** diferencial/visão.
- Os itens são propostas de produto e critérios para discussão, não autorização para implementar tudo de uma vez.

---

## 1. Resumo executivo

O HomeDice já é mais do que uma tela vazia: tem editor 2D com terreno e props, ferramentas de seleção/borracha/pan/sala/parede/estrada, rótulos, upload e biblioteca simples de imagens, grade e zoom, edição de propriedades, gravação local ou na API, importação/exportação JSON, fog configurável, publicação para a sessão, portas/luzes interativas e uma visualização 3D. A sessão também tem biblioteca de cenários com imagem de fundo.

O principal salto agora não é simplesmente “colocar mais ícones”. É tornar o documento do mapa e o fluxo de edição sólidos para permitir:

1. **Mapas de tamanho e escala controláveis**, com coordenadas de mundo e alinhamento confiável da grade.
2. **Undo/redo e salvamento resilientes**, porque cada gesto deve ser reversível e mapas grandes não podem perder trabalho.
3. **Seleção, camadas e ferramentas previsíveis**, sem misturar terreno, caminhos, salas, props, segredos e elementos de jogo em uma única lista.
4. **Uma biblioteca organizada e legalmente segura**, com conteúdo medieval e contemporâneo real, busca, categorias e fontes/licenças rastreáveis.
5. **Saídas úteis para a mesa**, incluindo PNG/PDF/impressão, cópia do mestre sem segredos e visão do jogador.
6. **Um roadmap em camadas**: primeiro editor confiável; depois ferramentas vetoriais, andares, iluminação e fog manual; por fim geração procedural, colaboração e outros recursos “uau”.

QuestWick é a referência de **velocidade e acessibilidade**: escolher um tipo de cena, gerar mapa mobiliado/iluminado, retocar, exportar/imprimir e usar em tela pequena. DungeonFog é a referência de **profundidade de edição**: ferramentas especializadas, propriedades de salas/segmentos, grupos, visibilidade/trava/ordenação, níveis, iluminação e gestão de assets.

## 2. Pesquisa das referências

### QuestWick — Cartographer

Com base nas páginas oficiais consultadas:

- Abre no navegador sem instalação e permite começar sem conta; a versão gratuita com conta mantém mapas na nuvem.
- Parte de geradores por tipo de cena (ex.: masmorra, caverna, cripta, natureza, vila, ruas, taverna, navio, base militar, fundo do mar e estação espacial).
- Os geradores usam configurações como fantasia, antigo, gótico, era dos veleiros, moderno, ficção científica e cyberpunk.
- O fluxo apresentado é: **gerar → pintar/vestir → mover objetos → guardar/exportar/imprimir**.
- O mapa já pode vir mobiliado e iluminado; é possível repintar, trocar/posicionar props, esconder segredos e criar áreas nomeadas/saídas na integração com aventura.
- A página de criação descreve catálogo de props pesquisável, com categorias/estilos e opção de trocar pelo equivalente de outro visual; permite tokens próprios e exportação/importação de arquivos.
- A integração de aventura leva o mapa a uma cena com fog revelado durante a exploração, itens/baús e áreas com eventos.
- Dá atenção explícita a **imprimir em escala de miniaturas**, PDF multipágina, tamanhos de papel e uma cópia para jogadores que omite portas secretas e armadilhas.
- O site documenta uso em celular/tablet: arrastar para pintar, tocar para mover objetos, pinça para zoom/pan. Mapas locais permanecem no dispositivo e podem ser sincronizados com conta.
- A interface de criação descrita no site privilegia uma tarefa direta; a página pública não documenta cada controle, então os detalhes de interação fina aqui não são presumidos.

**Lições aplicáveis ao HomeDice:** onboarding sem fricção, mapas-base prontos, presets por gênero/época, impressão/escala, saída segura para jogadores, adaptação ao toque e ligação contextual mapa↔sessão.

### DungeonFog

Com base nas páginas oficiais de produto e tutoriais:

- O dashboard separa mapas próprios, pastas/campanhas, mapas públicos/comunitários, templates e mapas recentes; também descreve área de itens apagados e histórico de mapa.
- O editor tem ferramentas dedicadas para seleção, salas, pintura de salas, props, tokens, portas/janelas, pincel, formas, caminhos, texto e redimensionamento.
- A documentação mostra atalhos de teclado por ferramenta, além de salvar, undo e redo.
- Salas são desenhadas por pontos com snap à grade; Shift pode suspender o snap. A sala pode ter tipo, textura de piso/parede e espessura das paredes.
- Tipos de sala citados incluem normal, abaixo do solo, caverna e avançado; segmentos de parede podem ter estilo próprio e ser ocultados. Há segmentos retos, circulares e curvos.
- Pincéis e formas podem ser editados depois de desenhados; o update V5 descreve adicionar/remover pintura, recolher cores/texturas de uma área existente, duplicar/transformar salas, separar paredes e duplicar andares.
- O painel de camadas permite ordenar, agrupar, ocultar e travar conteúdo. O painel de níveis permite criar/apagar/reordenar andares e visualizar outros níveis em transparência.
- A iluminação é editável em nível de mapa, sala e prop: ambiente, luzes pontuais/direcionais, cor/intensidade/alcance, bloqueio de luz e sombras.
- O fluxo de conteúdo tem Asset Manager, coleções próprias e props customizados; há exportação de imagem em JPG/PNG/PDF, notas do mestre e visualizador de campanha/jogadores com fog.
- O editor também diferencia decoração de mapa dos objetos de jogo, permitindo ocultar decoração na exportação e criar legendas/listas de objetos.

**Lições aplicáveis ao HomeDice:** tarefas especializadas, painéis contextuais, estrutura explícita de camadas/andares, edição posterior de traços, iluminação por propriedades e uma diferença clara entre decoração, informação secreta e o que é visível aos jogadores.

### Observação sobre diferenças

QuestWick descreve um caminho de geração e mesa extremamente acessível; DungeonFog documenta um editor manual mais profundo e granular. Não é necessário reproduzir os dois produtos integralmente. O HomeDice pode combinar a rapidez de um com a clareza/controle do outro, mantendo seu próprio estilo e o vínculo direto com a campanha/sessão.

---

## 3. Inventário do HomeDice analisado

Análise estática de `rpg_table_app/lib/map_editor_screen.dart`, `map_editor_models.dart`, `map_visuals.dart`, `main.dart`, `RpgTable.Api/Models/MapEditorModels.cs` e `RpgTable.Api/Services/MapEditorStore.cs`.

| Área | Estado atual observado | Oportunidade |
|---|---|---|
| Criação e projetos | **[feito]** novo mapa, nome, seletor de projetos; modo standalone/local e modo ligado à campanha | Templates, busca, duplicação, pastas, miniaturas, lixeira/histórico |
| Terreno | **[feito]** pincel pinta células; troca uma célula já existente; paleta tem 11 texturas | tamanho de pincel, preenchimento, seleção de região, variantes, autotile/transições |
| Props/assets | **[feito]** props colocados por clique, rotação/escala, upload de imagem/GIF, fundo e lista simples de uploads | arrastar, busca/categorias/coleções, múltipla seleção, duplicar/flip/alinhamento e conteúdo coerente por cenário |
| Formas e caminhos | **[parcial]** traços de sala retangular, parede e estrada; salvam pontos, largura e cor | tipo semântico não persistido, geometria pouco editável, sem curva/área/pintura de sala |
| Seleção | **[parcial]** seleciona/move props; painel de propriedades edita escala/rotação e rótulo | seleção de sala/traço, handles, multi-select, snap, copiar/colar e ordem de empilhamento |
| Tela | **[feito/parcial]** zoom 40–300%, pan por ferramenta/botão do meio e reset | dimensão finita implícita, coordenadas normalizadas, sem minimapa/fit-to-map/controles touch completos |
| Grade | **[parcial]** alterna tamanhos internos 24/32/48 px; grade desenhada no canvas | configuração real de tipo/escala/unidades, snap consistente, origem/offset e alinhamento de mapa importado |
| Salvar/importar | **[feito/parcial]** debounce, JSON import/export, SharedPreferences no standalone e API por campanha | histórico, autosave recuperável, conflitos, versões de schema, export PNG/PDF |
| Sessão | **[feito]** publicação de projeto; portas/luzes interagem; fog visual para jogadores; cenários com upload e célula | edição de fog, tokens/visão real, luz bloqueada por paredes, permissão/saída de jogador refinada |
| Visual | **[feito]** água com brilho, folhas caindo em árvores, sombras suaves em props | controles de efeitos, outros efeitos por camada, respeitar performance e preferência de movimento reduzido |
| 3D | **[feito/parcial]** visualização 3D; pintura/borracha/props suportados conforme modo | paridade com edição 2D, objetos 3D/andares e integração clara com o modelo espacial |
| Conteúdo/épocas | paleta de editor observada é majoritariamente fantasia/medieval | pacotes contemporâneos e outros estilos, filtro por cenário e direitos de distribuição |

### Riscos e observações técnicas do inventário

1. A posição é persistida em proporção (`x`/`y` de 0 a 1) do canvas que estiver sendo renderizado. Isso dificulta especificar um mapa com dimensões/unidades fixas e pode mudar relações ao trocar tamanho/aspecto da tela.
2. Grade, terreno, props e traços usam caminhos de interação separados; transformações/hit testing precisam de regra única quando crescerem os recursos.
3. O modelo `MapEditorRoad` guarda pontos, largura e cor, mas não guarda um `tool/type` (parede, estrada, contorno de sala etc.). A distinção visual é decidida no ato de desenhar e se perde como semântica após salvar.
4. “Desfazer último traço” só remove o último caminho; não há pilha geral de ações undo/redo para movimentos, pintura, exclusão ou propriedades.
5. O apagador atual remove tiles/props built-in próximos, mas não é um apagador geral de cada tipo de objeto/traço.
6. A lista de props visível no editor contém props Kenney de fantasia; o servidor tem allowlist de IDs `modern_*` e outros nomes que não aparecem na pasta/paleta local examinada. Antes de divulgar conteúdo moderno, validar existência, licença, inclusão no bundle Flutter e renderização na sessão.
7. Assets de origem incerta já são citados em `assets/map_props/ASSET-SOURCES.md`; manter o aviso e não distribuir publicamente sem confirmar direitos.
8. A configuração atual de fog é habilitar/opacidade/alcance; o `FogPainter` da sessão abre círculos a partir de pontos de revelação. Isso não equivale a uma ferramenta manual de pintar/ocultar áreas nem a line-of-sight por paredes.
9. Limites atuais da API incluem até 500 elementos, 300 traços e 5.000 pontos por traço. Crescer catálogo/geração pede rever serialização, desempenho, validação e mensagens de limite.

---

## 4. Backlog proposto

### Fase 0 — Fundamentos e confiança do editor (P0)

- [ ] **MAP-001 — Contrato de coordenadas e tamanho do mapa.** Substituir a dependência acidental do tamanho do widget por dimensões explícitas do documento (largura/altura/unidade ou grid); converter versões antigas sem deslocar objetos.
- [ ] **MAP-002 — Versão do formato do projeto.** Adicionar `schemaVersion`, migrações testadas e importação que explique incompatibilidades sem apagar o mapa.
- [ ] **MAP-003 — Undo/redo transacional global.** Desfazer/refazer pintura, apagar, mover, redimensionar, rotação, rótulo e traços; um gesto contínuo de pincel vira uma ação lógica, não centenas de passos.
- [ ] **MAP-004 — Autosave resiliente.** Mostrar salvando/salvo/erro, salvar mudanças pendentes antes de sair, permitir recuperar rascunho após recarga/quebra e não sobrescrever silenciosamente uma versão mais nova.
- [ ] **MAP-005 — Corrida de salvamento.** Enfileirar ou versionar salvamentos para que uma requisição mais lenta não substitua o estado mais recente; testar offline/reconexão.
- [ ] **MAP-006 — Coordenadas unificadas.** Centralizar canvas↔tela↔mundo e zoom/pan em um conversor testado; clicar, arrastar, pintar e selecionar devem atingir o mesmo ponto sob zoom.
- [ ] **MAP-007 — Registro único de assets.** Criar catálogo declarativo com ID, caminho, categoria, estilo, dimensões, escala padrão, tags e licença; gerar/validar allowlist API e paletas para evitar ID sem imagem.
- [ ] **MAP-008 — Auditoria dos assets já anunciados.** Confirmar arquivos de todos os `builtin:*` aceitos pela API (incluindo modern/RL/nature), removendo IDs quebrados ou adicionando imagens licenciadas ao app antes de oferecê-los.
- [ ] **MAP-009 — Limites e desempenho de documento.** Testar mapas com 500+ elementos, múltiplos traços e imagens grandes; reportar limite atingido sem travar nem perder o que já foi salvo.
- [ ] **MAP-010 — Testes de gestos sob transformações.** Cobrir zoom, pan, proporções distintas, paint/erase, drag de prop e início/fim de traço em desktop e toque.
- [ ] **MAP-011 — Corrigir o escopo do apagador.** Permitir apagar elemento selecionado, traço, região e tipo elegível, com preview do alvo e undo; não apagar background ou camada bloqueada por acidente.
- [ ] **MAP-012 — Estado de projeto sem ambiguidades.** Diferenciar mapa novo não salvo, sem alterações, salvando, falha e versão desatualizada; dar ação clara de tentar de novo/baixar cópia.
- [ ] **MAP-013 — Migração de `roads` para entidades semânticas.** Persistir tipo (parede, estrada, contorno/sala, caminho, forma livre), estilo e propriedades, mantendo leitura de mapas legados.
- [ ] **MAP-014 — Política de assets e licença.** Documentar fonte/licença por arquivo e bloquear publicação/empacotamento dos itens cuja origem não está comprovada.
- [ ] **MAP-015 — Plano de performance das animações.** Desativar/reduzir efeitos fora da tela, quando não selecionados, sob “reduzir movimento” e em dispositivos lentos; medir custo por tile/prop.

### Fase 1 — Fluxo diário e ergonomia (P1)

- [ ] **MAP-016 — Layout de editor com hierarquia clara.** Agrupar ferramentas principais, opções da ferramenta ativa, biblioteca e canvas; reduzir a barra horizontal sempre visível e deixar controles avançados em painéis.
- [ ] **MAP-017 — Painel contextual de propriedades.** Alterar controles conforme seleção (tile, prop, rótulo, sala, caminho, porta, luz), sem oferecer opções inúteis e sem ocultar as opções básicas no celular.
- [ ] **MAP-018 — Atalhos editáveis e ajuda rápida.** Seleção, pincel, prop, sala, parede, texto, undo/redo, apagar, zoom e pan; mostrar dica de atalho no tooltip e não capturar teclas enquanto se digita.
- [ ] **MAP-019 — Cursor/preview da ferramenta.** Mostrar textura/prop em ghost, tamanho do pincel, célula de snap e forma antes do clique; trocar cursor/dica de acordo com ferramenta ativa.
- [ ] **MAP-020 — Pan e zoom consistentes.** Roda com zoom ancorado no cursor, pinça com dois dedos, pan com botão do meio/space+drag e controles de zoom/reset visíveis.
- [ ] **MAP-021 — Fit, 100% e enquadrar seleção.** Adicionar “ajustar mapa à tela”, “tamanho real” e “centralizar seleção” para evitar depender de pan manual.
- [ ] **MAP-022 — Grade configurável de verdade.** Exibir/ocultar, quadrada/hexagonal, espaçamento, cor/opacidade, origem e unidades; snap independente da visibilidade.
- [ ] **MAP-023 — Snap temporário e permanente.** Snap de pontos/props à grade; modificador temporário para desenhar fora dela, seguindo o padrão de tecla modificadora documentado por ferramentas maduras.
- [ ] **MAP-024 — Alinhamento de mapa importado.** Ajustar tamanho, offset e rotação da grade sobre imagem de cenário; guardar calibração no projeto e permitir reabrir o ajuste.
- [ ] **MAP-025 — Seleção por clique sem surpresa.** Definir prioridade entre elementos sobrepostos; oferecer ciclo/atalho para selecionar objeto de baixo e indicação visual do selecionado.
- [ ] **MAP-026 — Transform handles.** Arrastar para mover, alças para escala, alça de rotação e entrada numérica; manter proporção opcional e permitir duplicar enquanto arrasta.
- [ ] **MAP-027 — Multi-select e caixa de seleção.** Selecionar por shift/click e por retângulo; mover, alinhar, distribuir, agrupar/desagrupar, duplicar e excluir em conjunto.
- [ ] **MAP-028 — Copiar/colar e duplicar.** Atalhos, posição previsível (offset curto ou cursor), IDs novos e suporte a grupos/seleção múltipla.
- [ ] **MAP-029 — Flip horizontal/vertical e rotação rápida.** Aplicar a props/asset selecionado ou grupo; incluir 90° e rotação livre.
- [ ] **MAP-030 — Ordem de empilhamento.** Enviar para frente/trás, uma posição acima/abaixo e manter ordem no documento/sessão/exportação.
- [ ] **MAP-031 — Tamanho do pincel e traço contínuo.** Diâmetro em células, espaçamento de carimbo, suavização de traço e opção de pintar quadrado/círculo.
- [ ] **MAP-032 — Preenchimento e seleção de terreno.** Balde de preenchimento contíguo, preencher seleção, retângulo/elipse e tolerância configurável.
- [ ] **MAP-033 — Variação para pincel de terreno.** Alternar aleatoriamente variantes compatíveis, rotação/reflexo por célula opcional e padrão determinístico salvo no projeto.
- [ ] **MAP-034 — Paleta com busca e categorias.** Filtro por medieval, moderno, natureza, construção, mobília, iluminação e tags; favoritos e recentes sem rolar uma faixa enorme.
- [ ] **MAP-035 — Biblioteca de assets em grade.** Miniaturas, nome, categoria, favoritos, busca, upload/seleção, metadados e preview maior; conservar uma opção compacta para telas pequenas.
- [ ] **MAP-036 — Coleções/pacotes de assets.** Agrupar por autor, licença, campanha e estilo; ativar/desativar pacote sem quebrar os mapas já criados.
- [ ] **MAP-037 — Arrastar asset da biblioteca para o mapa.** Pré-visualizar posição e snap, sem exigir selecionar prop e depois clicar separadamente.
- [ ] **MAP-038 — Configurações de prop.** Escala, rotação, opacidade, flip, bloqueio, visibilidade e tags; incluir escala padrão por asset e substituição de instância.
- [ ] **MAP-039 — Painel de objetos/outline.** Listar elementos por camada/grupo, localizar seleção e renomear; busca por nome e ações de ocultar/travar.
- [ ] **MAP-040 — Gestão de projetos.** Tela de mapas com miniatura, nome, data, filtro, ordenação, duplicar, renomear e excluir com confirmação/recuperação.
- [ ] **MAP-041 — Templates pessoais.** Salvar um mapa base ou uma sala/área como template e reutilizar sem alterar o original.
- [ ] **MAP-042 — Dica contextual e onboarding.** Primeira execução guiada: gerar/abrir mapa, pintar, colocar prop, mover/zoom, salvar e publicar na sessão; dicas podem ser dispensadas.
- [ ] **MAP-043 — UX para celular/tablet.** Barra compacta, alvos de toque adequados, gesto de pinça, toque para selecionar/mover, propriedades em sheet e nenhum controle essencial escondido horizontalmente.
- [ ] **MAP-044 — Acessibilidade de controles.** Semântica/labels, foco por teclado, contraste dos estados ativos, ferramentas acessíveis sem depender apenas de cor e zoom de interface.
- [ ] **MAP-045 — Preferências do editor.** Persistir ferramenta/paleta recente, visibilidade da grade, zoom padrão e preferência de movimento por usuário/dispositivo.

### Fase 2 — Ferramentas de construção e organização (P1/P2)

- [ ] **MAP-046 — Sala poligonal com fechamento explícito.** Criar por pontos/clicks e fechar no primeiro ponto/duplo clique/Enter; cancelar com Escape e mostrar preview.
- [ ] **MAP-047 — Edição posterior de vértices.** Selecionar sala/caminho e mover pontos/segmentos sem redesenhar; inserir/remover ponto e desfazer individualmente.
- [ ] **MAP-048 — Sala como entidade semântica.** Propriedades de nome, piso, parede interna/externa, espessura, preenchimento, sombra, tags e notas de mestre.
- [ ] **MAP-049 — Tipos de sala prontos.** Normal, exterior/sem parede, subterrânea, caverna irregular e customizada; controles numéricos devem ter preview e random seed estável.
- [ ] **MAP-050 — Paredes especializadas.** Segmento reto/curvo/circular, espessura, cor/material, contorno interior/exterior e alternância de parede oculta/secreta.
- [ ] **MAP-051 — Porta/janela vinculada à parede.** Inserir sobre parede, ajustar largura/rotação/sentido de abertura, abrir/fechar e propriedades de bloqueio de luz/visão.
- [ ] **MAP-052 — Pincel de piso editável.** Pintar/remover regiões de um layer; modificar depois, variar textura e copiar propriedades de uma área.
- [ ] **MAP-053 — Ferramenta de formas.** Retângulo, elipse, polígono e forma livre com preenchimento/contorno; editar e converter forma compatível em sala.
- [ ] **MAP-054 — Caminhos e estradas configuráveis.** Tipos semânticos (trilha, estrada de terra, pedra, trilho, rio), largura e estilo; preview de junções/cruzamentos.
- [ ] **MAP-055 — Etiquetas avançadas.** Texto com fonte/tamanho/cor/contorno/fundo/alinhamento, rotação, escala, chamada/seta e opção decorativa.
- [ ] **MAP-056 — Legenda automática.** Criar legenda de salas, símbolos/props relevantes ou objetos de decoração; atualizar lista e permitir excluir itens secretos da legenda pública.
- [ ] **MAP-057 — Dimensão e redimensionamento do mapa.** Definir largura/altura em células/unidades; âncora ao aumentar/cortar; decidir se conteúdo se move, escala ou fica no lugar.
- [ ] **MAP-058 — Redimensionar/repetir background corretamente.** Ajuste de imagem: cobrir/conter, cortar, repetir, opacidade e travar como fundo; manter proporção e calibração da grade.
- [ ] **MAP-059 — Layers editáveis.** Criar/renomear/reordenar layers (terreno, paredes, props, tokens, efeitos, decoração, mestre); cada layer tem visibilidade, lock e opacidade.
- [ ] **MAP-060 — Grupos no painel de layers.** Agrupar conteúdo relacionado, recolher/expandir, alterar visibilidade/trava em lote e evitar seleção involuntária.
- [ ] **MAP-061 — Separar decoração de conteúdo de jogo.** Marcar rótulos, molduras, bússola, escala e ornamentos como decoração; exportação do jogador pode excluir decoração ou conteúdo de mestre por opção.
- [ ] **MAP-062 — Andares/níveis.** Criar, renomear, reordenar e apagar níveis; escolher nível ativo e ver silhueta dos níveis acima/abaixo com opacidade.
- [ ] **MAP-063 — Salas por nível.** Filtrar painel para conteúdos de um nível/sala; trocar de sala sem deslocar objetos nem perder propriedades.
- [ ] **MAP-064 — Duplicar sala/nível com conteúdo.** Fazer cópia de toda a geometria e objetos do escopo escolhido; renomear e manter relações internas.
- [ ] **MAP-065 — Transformar grupo/sala.** Mover, girar e escalar em conjunto sem separar prop da sala nem alterar a posição relativa dos elementos.
- [ ] **MAP-066 — Lock para edição segura.** Travar fundo, layer, grupo ou elemento; objetos bloqueados não movem/apagam, mas podem continuar visíveis.
- [ ] **MAP-067 — Objetos ocultos/secretos no editor.** Estado de visibilidade de mestre/jogador separado da visibilidade local; sinalização inequívoca de segredo e preview de jogador.
- [ ] **MAP-068 — Notas de mestre por mapa/sala/objeto.** Texto privado, tags e referências à campanha; invisível no export público e na sessão do jogador.
- [ ] **MAP-069 — Histórico de versões do projeto.** Snapshot após marco/salvamento, diff resumido e restaurar cópia sem destruir versão atual.
- [ ] **MAP-070 — Lixeira e restauração.** Exclusão recuperável de mapas, grupos, layers e assets enquanto houver referência ou janela de retenção.

### Fase 3 — Assets, estilos e criação rápida (P1/P2/P3)

- [ ] **MAP-071 — Pacote medieval completo com licença verificada.** Pisos, paredes, portas, janelas, mobiliário, comida, armas, objetos cotidianos, vegetação e props urbanos consistentes entre si.
- [ ] **MAP-072 — Pacote contemporâneo completo.** Interior residencial/escritório, rua, veículos, hospital, escola, loja, iluminação urbana, mobiliário e acessórios com licença compatível e autoria documentada.
- [ ] **MAP-073 — Temas visuais por época/gênero.** Medieval/fantasia, contemporâneo, histórico, terror, sci-fi e cyberpunk; trocar catálogo e presets sem converter/alterar os IDs dos objetos existentes.
- [ ] **MAP-074 — Consistência visual dos pacotes.** Inspecionar recortes, transparência/halos, resolução, escala e sombra; rejeitar sprites com fundos retangulares ou estilos incompatíveis.
- [ ] **MAP-075 — Asset Manager de campanha.** Upload, renomear, tags, coleções, preview, metadados, licença e ver quais mapas usam um asset antes de removê-lo.
- [ ] **MAP-076 — Substituir asset sem reposicionar instâncias.** Trocar um prop por outro mantendo posição/rotação/escala, com pré-visualização e undo.
- [ ] **MAP-077 — Palette de amostras e favoritos.** Pipeta para copiar textura/cor/estilo de uma área; favoritos por campanha e recentes por sessão.
- [ ] **MAP-078 — Espalhar props com variação.** Pincel de props para árvores/rochas/detritos com densidade, distância mínima, rotação e escala aleatórias controladas por seed.
- [ ] **MAP-079 — Seleção aleatória de variações.** Um grupo de assets equivalentes pode escolher visual diferente por colocação sem duplicar ferramentas.
- [ ] **MAP-080 — Biblioteca de símbolos e portas.** Props que se encaixam em célula/parede, com orientação e ancoragem previsíveis; tooltips e exemplos.
- [ ] **MAP-081 — Importar asset com validação.** Limite de tamanho/dimensão/formato, conversão segura, feedback de progresso e erro acionável; no modo local explicar armazenamento disponível.
- [ ] **MAP-082 — Otimizar imagens importadas.** Thumbnails, cache, resolução de render e limpeza de dados embutidos em JSON; nunca reescrever o original silenciosamente.
- [ ] **MAP-083 — Galeria de mapas-base.** Modelos prontos por cenário (taverna, ruína, apartamento, loja, estação, rua, acampamento), editáveis e identificados como template.
- [ ] **MAP-084 — Gerador rápido por tipo de local.** Gerar um rascunho apropriado ao local e gênero, mobiliado, com iluminação e conectividade básica; seed e botão de gerar variação.
- [ ] **MAP-085 — Controles do gerador explicáveis.** Tamanho, densidade, salas, acessibilidade, saídas, estilo e nível de complexidade; poder desligar geração de props/segredos.
- [ ] **MAP-086 — Gerador de dungeon/edifício.** Produzir planta conectada e editável (não uma imagem achatada), com quartos, corredores, entradas e espaços para encontro.
- [ ] **MAP-087 — Gerador de ambiente exterior/urbano.** Rascunhar ruas, blocos, áreas verdes, trilhas, muros e pontos de interesse; regras específicas para cidade atual e vila medieval.
- [ ] **MAP-088 — Re-seed seletivo.** Regenerar só uma sala/região/categoria de objeto mantendo as partes manuais e permitir comparar antes/depois.
- [ ] **MAP-089 — “Vestir mapa” sem sobrecarregar.** Preencher salas vazias com props contextuais respeitando portas/caminhos, com densidade e botão de limpar/voltar.
- [ ] **MAP-090 — Templates de usuário e campanha compartilháveis.** Exportar template com licença/atribuição e importar sem sobrescrever arquivos já usados.

### Fase 4 — Fog, luz e uso na sessão (P1/P2)

- [ ] **MAP-091 — Fog manual com pincel.** Alternar “revelar” e “ocultar”, tamanho suave/duro, undo/redo e estado persistente; mestres podem pré-preparar exploração.
- [ ] **MAP-092 — Fog por formas.** Retângulo, polígono, sala ou região conectada; operações revelar, esconder, limpar, juntar e inverter.
- [ ] **MAP-093 — Fog mestre/jogador em preview.** Alternar a tela para ver exatamente o que jogadores enxergam, incluindo camadas secretas, background e decoração.
- [ ] **MAP-094 — Fog sincronizado e persistente por sessão.** Salvar revelações por campanha/mapa, sincronizar para todos e permitir resetar para estado preparado pelo mestre.
- [ ] **MAP-095 — Token de visão configurável.** Raio por personagem/token, visão noturna, cones de visão e bloqueio por paredes/portas; separar do simples raio global atual.
- [ ] **MAP-096 — Line-of-sight por geometria.** Usar paredes e portas como barreiras; validar cantos, portas abertas/fechadas e segmentos ocultos com casos geométricos.
- [ ] **MAP-097 — Propriedades de visão dos elementos.** Paredes bloqueiam visão; vidro, fumaça, cortinas, portas e aberturas podem ter comportamento diferente.
- [ ] **MAP-098 — Luz ambiente por cena/andar/sala.** Cor/intensidade, ligado/desligado e presets dia/noite; ativar sem exigir criar uma luz por objeto.
- [ ] **MAP-099 — Luz por objeto.** Cada fonte pode configurar cor, raio, intensidade, cone/direção e deslocamento; gizmos permitem ajuste direto no mapa.
- [ ] **MAP-100 — Luz e sombra com custo controlado.** Luzes opcionais afetam elementos indicados; quality setting, limite razoável e fallback para visual simples em celular.
- [ ] **MAP-101 — Props interativos extensíveis.** Baú, alavanca, porta, luz, armadilha e ponto de interesse com estado/ação/permissão definido; interação auditável na sessão.
- [ ] **MAP-102 — Publicação segura e previsível.** Preview de jogador antes de publicar, confirmação do que será visível, estado sincronizado e opção de reverter para versão anterior.
- [ ] **MAP-103 — Múltiplas cenas/mapas na campanha.** Vincular mapa a cena/local; mudar cena sem perder posição/fog da anterior; nomes e miniaturas.
- [ ] **MAP-104 — Câmera da sessão e enquadramento.** “Ver mapa todo”, centrar em tokens, seguir personagem opcional e controles consistentes em desktop/celular.
- [ ] **MAP-105 — Marcadores e ping.** Apontador temporário do mestre, marcador de foco e rótulo breve que não altera o conteúdo permanente.
- [ ] **MAP-106 — Efeitos visuais opcionais.** Água, fogo, fumaça, chuva, neve, folhas, poeira e energia em layer de efeitos, com intensidade, pausa e opção “reduzir movimento”.
- [ ] **MAP-107 — Tokens dentro do modelo de camada.** Ordenar/ocultar/travar tokens e decidir se pertencem ao editor ou à sessão; edição não deve alterar fichas de personagem.
- [ ] **MAP-108 — Log de mudanças do mestre.** Registrar publicação, abertura de porta, luz, mudança de fog e troca de cena para depuração e retomada.

### Fase 5 — Exportação, compartilhamento e “uau” (P2/P3)

- [ ] **MAP-109 — Exportar PNG/JPG em resolução escolhida.** Exportar mapa inteiro ou seleção, com/sem grade, tokens, decoração, rótulos, efeitos e fog.
- [ ] **MAP-110 — PDF para impressão.** Escolher escala física da célula, tamanho de papel, margem/orientação, mosaico multipágina e página-guia de montagem.
- [ ] **MAP-111 — Exportar versão dos jogadores.** Um clique remove segredos, notas, portas secretas e layers privados; revisar visualização final antes de baixar.
- [ ] **MAP-112 — Exportar JSON robusto e compacto.** Preservar versão de esquema e assets embutidos/referenciados; alertar quando o arquivo ficar grande; teste round-trip.
- [ ] **MAP-113 — Exportar para VTT/formatos externos.** Estudar formatos compatíveis de uso comum; exportar imagem e alinhamento da grade/metadados sem prometer compatibilidade não testada.
- [ ] **MAP-114 — Compartilhar cópia e template.** Link com permissão clara: visualizar, clonar ou editar; autoria, licença e conteúdo necessário acompanham o compartilhamento.
- [ ] **MAP-115 — Galeria privada da campanha.** Encontrar e reutilizar mapas, templates, cenários e objetos dentro da campanha com thumbnail e filtros.
- [ ] **MAP-116 — Biblioteca comunitária moderada.** Publicar/clonar mapas com atribuição, denúncia, licença e indicação explícita de assets embutidos/de terceiros.
- [ ] **MAP-117 — Snapshot de mapa para handout.** Criar imagem de referência estilizada com título, bússola, escala, legendas e opção sem elementos de combate.
- [ ] **MAP-118 — Medição no mapa.** Distância, linha, área e rota com unidades por célula; medir mesmo sem grade visível e indicar regra de diagonal configurável.
- [ ] **MAP-119 — Ferramenta de medição/ping de combate.** Mostrar medida temporária na sessão, sem criar um traço permanente no projeto.
- [ ] **MAP-120 — Integração “mapa → cena → aventura”.** Selecionar área/porta/saída e associar descrição/nota/gancho; permitir que sessão revele local com dados de campanha.
- [ ] **MAP-121 — Coautoria com presença.** Futuro: dois mestres editam com cursores/seleções visíveis, locks de conflito e undo por autoria; não iniciar sem versionamento e sincronização confiáveis.
- [ ] **MAP-122 — Sugestões assistidas/IA como rascunho.** Propor layout, lista de props ou variações por prompt, nunca substituir silenciosamente o mapa; preview, seed e undo obrigatórios.
- [ ] **MAP-123 — Mapa 3D a partir da planta.** Evoluir a visualização 3D para paredes/andares com altura, portas, iluminação e export de captura; manter a planta 2D como fonte editável.
- [ ] **MAP-124 — Catálogo de assets feito pela comunidade.** Futuro: pacotes instaláveis com licença, versão, tags, compatibilidade e mecanismo para retirar conteúdo sem quebrar projetos.

---

## 5. Sugestão de ordem de execução

1. **Primeiro:** MAP-001 a MAP-015 — coordenadas/schema, undo/redo, persistência e auditoria de assets. Sem isso, recursos avançados ampliam dívida e risco de perda de trabalho.
2. **Depois:** MAP-016 a MAP-045 — qualidade de interação e organização. Isso melhora o editor todo antes de crescer a paleta.
3. **Em seguida:** MAP-046 a MAP-070 — entidades de mapa, salas, layers e andares; dividir o modelo e a UI por capacidades.
4. **Construir conteúdo em paralelo com validação jurídica:** MAP-071 a MAP-090. A expansão medieval/moderna depende de assets disponíveis, coerentes e licenciados.
5. **Integrar ao jogo:** MAP-091 a MAP-108 — fog manual, luz e interação, usando geometria semântica já estabilizada.
6. **Polir distribuição e apostar em diferenciais:** MAP-109 a MAP-124 — exportação, impressão, compartilhamento, geração, IA e coautoria.

## 6. Primeira entrega recomendada (MVP de aprimoramento)

Uma primeira tranche de escopo controlado que já muda a qualidade do editor:

- MAP-001: dimensões fixas e coordenadas de mundo com migração.
- MAP-003: undo/redo para as ações mais usadas.
- MAP-007/008/014: registro e auditoria de assets/licenças, incluindo confirmar os assets contemporâneos.
- MAP-016/017/019: hierarquia de ferramentas, opções contextuais e preview do cursor.
- MAP-022/023: grade com visibilidade, snap e ajuste confiáveis.
- MAP-034/035: busca/categorias/miniaturas na biblioteca.
- MAP-046/047: sala poligonal editável, mantendo a sala retangular atual como atalho rápido.
- MAP-059: layers mínimos de terreno, traços, props e decoração, com visibilidade e lock.
- MAP-091/093: fog manual inicial e preview de jogador.
- MAP-109: PNG de alta resolução com opções de grade/decoração.

### Critério de “pronto” para cada item

Uma história só deve sair do backlog quando: comportamento tiver critério de aceitação testável; o formato persistido tiver teste de ida/volta e migração quando necessário; os gestos estiverem testados em zoom e toque; a sessão/export refletirem o mesmo documento; direitos de assets estiverem documentados; e o resultado visual tiver sido conferido em tela, não apenas compilado.

---

## 7. Fontes consultadas

### Oficiais

- QuestWick — Cartographer/map maker: <https://questwick.com/map-maker>
- QuestWick — visão geral do produto, geradores, estilos e catálogo: <https://questwick.com/create>
- QuestWick — planos/limites de armazenamento: <https://questwick.com/pricing>
- DungeonFog — Beginner's Guide/editor e atalhos: <https://www.dungeonfog.com/support/tutorials/beginners-guide/>
- DungeonFog — salas e ferramentas vetoriais: <https://www.dungeonfog.com/support/tutorials/room-tool/>
- DungeonFog — levels/layers: <https://www.dungeonfog.com/support/tutorials/layers-levels/>
- DungeonFog — lighting: <https://www.dungeonfog.com/support/tutorials/lighting/>
- DungeonFog — update V5 (pincéis, formas, duplicar/transformar salas e níveis): <https://www.dungeonfog.com/news/battlemap-editor-update-v5/>
- DungeonFog — map decoration: <https://www.dungeonfog.com/news/map-decoration/>
- DungeonFog — mapa/asset library e limitações por plano: <https://www.dungeonfog.com/startmapping>

### Código HomeDice consultado

- `rpg_table_app/lib/map_editor_screen.dart`
- `rpg_table_app/lib/map_editor_models.dart`
- `rpg_table_app/lib/map_visuals.dart`
- `rpg_table_app/lib/main.dart`
- `rpg_table_app/test/map_paint_drag_test.dart`
- `rpg_table_app/test/map_editor_models_test.dart`
- `rpg_table_app/test/map_visuals_test.dart`
- `rpg_table_app/assets/map_props/ASSET-SOURCES.md`
- `RpgTable.Api/Models/MapEditorModels.cs`
- `RpgTable.Api/Services/MapEditorStore.cs`

**Nota:** a pesquisa foi baseada em documentação/páginas públicas. Não foi feita análise de conta privada nem engenharia reversa do código dos sites; funcionalidades que não estavam descritas publicamente foram marcadas como inspiração ou item a validar, não como fato observado.
