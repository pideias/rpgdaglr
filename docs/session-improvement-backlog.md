# Backlog de aprimoramento da sessão de RPG

## Objetivo

Levar a mesa de uma experiência que já permite conduzir sessões narrativas com apoio manual para uma mesa virtual mais completa, principalmente em combate. Este documento acompanha as tarefas de melhoria e o estado atual de cada prioridade.

> Estado: itens P0 implementados e validados neste ambiente em 14 de dezembro de 2026: testes Flutter, build Web e build da API passaram. A inspeção visual continua como verificação manual recomendada.

## P0 — Corrigir e completar a fog of war

### Estado observado

- O editor salva `fogEnabled`, `fogOpacity` e `visionRadius` no projeto do mapa.
- Na sessão, `_FogPainter` desenha uma camada escura estática e abre círculos nos pontos revelados.
- As revelações são associadas ao participante quando seu personagem se move.
- O renderer atual não usa fumaça animada. O modelo de revelação também não identifica a cena, o que pode misturar áreas reveladas ao trocar de mapa.

### Resultado desejado

Substituir a aparência estática por uma **camada de fumaça em GIF animado**, em movimento contínuo nas áreas ainda ocultas. A fumaça deve cobrir o mapa não revelado; as áreas reveladas pelos personagens devem continuar limpas e visíveis. O mestre deve poder inspecionar o mapa sem a máscara dos jogadores.

### Itens

- [x] Corrigir a composição da fog no tabuleiro: a máscara agora fica acima dos tokens; movimentos em cenários também criam revelações. Validação visual pendente.
- [x] Adicionar uma camada de fumaça GIF animada sobre as áreas ocultas.
- [x] Cobrir a área do mapa com a textura animada sem mosaico; manter uma máscara escura de fallback.
- [x] Manter áreas reveladas limpas e atualizar a revelação quando o personagem se mover.
- [x] Separar revelações por participante **e por cena/mapa**.
- [x] Permitir ao mestre revelar e cobrir áreas manualmente pelos controles do tabuleiro.
- [x] Tratar falha ao carregar o GIF com uma máscara estática.
- [x] Gerar textura procedural original e documentar sua origem em `docs/fog-smoke-asset.md`.

### Critérios de aceite

- Com a fog ligada, jogadores veem fumaça animada nas áreas não reveladas; o mestre vê o mapa normalmente.
- As áreas reveladas permanecem limpas, são privadas por jogador quando aplicável e persistem após recarregar a sessão.
- Revelações de uma cena não aparecem em outra.
- A fog continua protegendo o mapa se o GIF não carregar; o recurso funciona em desktop e celular sem travar nem acumular animações ao trocar de tela.

## P0 — Iniciativa e fluxo de combate

- [x] Criar um painel de combate que inclua personagens, NPCs e criaturas visíveis na cena.
- [x] Registrar e ordenar iniciativa; permitir ajuste manual pelo mestre.
- [x] Adicionar controles de próximo turno, rodada atual e encerramento do combate.
- [x] Destacar o combatente ativo no painel e no tabuleiro; sincronizar mudanças com todos os participantes.
- [x] Preservar o estado do combate ao recarregar a sessão.

### Critérios de aceite

- O mestre consegue iniciar, avançar e encerrar um combate sem manter a ordem de iniciativa fora do app.
- Todos veem a mesma ordem, rodada e combatente ativo após atualização ou reconexão.

## P1 — Movimento e ferramentas táticas

- [ ] Exibir distância entre tokens e oferecer régua/medição temporária no mapa.
- [ ] Definir se o movimento deve encaixar na grade e permitir configurar unidade por célula.
- [ ] Mostrar opcionalmente o deslocamento máximo por turno; não impor regras específicas sem configuração do sistema.
- [ ] Planejar ferramentas para alcance, linha, área e diagonal como recursos posteriores.

### Critérios de aceite

- Jogadores e mestre conseguem estimar distâncias sem contar visualmente as células.
- A medição é temporária e não altera o mapa publicado.

## P1 — Rolagens ligadas às fichas

- [ ] Permitir iniciar rolagens a partir de atributos, perícias, ataques e salvaguardas da ficha, quando esses dados estiverem disponíveis.
- [ ] Apresentar claramente dados, modificador e total antes de enviar o resultado à atividade da sessão.
- [ ] Definir suporte configurável para vantagem/desvantagem e outros formatos comuns, sem presumir que todos os sistemas usam as mesmas regras.
- [ ] Registrar o resultado completo no histórico compartilhado, não apenas uma linha resumida.

### Critérios de aceite

- O jogador consegue rolar uma característica da própria ficha sem copiar o modificador manualmente.
- A rolagem identifica autor, personagem, fórmula e resultado para todos os participantes autorizados.

## P1 — Estado de combate das fichas

- [ ] Avaliar quais dados de combate precisam de controles rápidos no tabuleiro além dos PV.
- [ ] Definir suporte para condições, recursos e duração de efeitos sem tornar a ficha dependente de um único sistema.
- [ ] Restringir alterações conforme papel e propriedade do personagem, mantendo sincronização entre participantes.

## P2 — Presença e comunicação

- [ ] Distinguir membros da campanha de participantes conectados no momento.
- [ ] Avaliar um chat de texto por campanha com histórico e permissões.
- [ ] Melhorar o indicador de conexão/reconexão da voz e apresentar claramente quando a sala não está conectada.

## P2 — Diário e retomada da sessão

- [ ] Separar atividade recente de um registro completo e pesquisável de eventos/rolagens.
- [ ] Permitir ao mestre guardar resumo, objetivos e notas privadas da sessão.
- [ ] Definir política de retenção e exportação do histórico.
- [ ] Documentar e testar backup/restauração dos dados persistidos da campanha.

## Referências técnicas

- Renderer do tabuleiro e fog: `rpg_table_app/lib/main.dart`
- Modelo do mapa e parâmetros da fog: `rpg_table_app/lib/map_editor_models.dart`
- Configuração da fog no editor: `rpg_table_app/lib/map_editor_screen.dart`
- Persistência de personagens, PV, rolagens e revelações: `RpgTable.Api/Services/CampaignAccessStore.cs`
