# Mesa RPG

Plataforma de mesa virtual em Flutter Web e ASP.NET Core, com identidade visual de fantasia para campanhas, personagens, mapas e documentos.

## Executar localmente (Windows)

Requisitos básicos: Flutter e .NET 10.

1. Execute `start-local.ps1` (ou `powershell -ExecutionPolicy Bypass -File .\start-local.ps1`).
2. Abra **http://localhost:5080**.
3. A API responde em **http://localhost:5080/health**.

O editor PDF já vem compilado. Para reconstruí-lo após alterar `pdf_editor`, instale Node.js 22.12+ e npm e execute `build-pdf-editor.ps1`.

## Executar localmente (Linux)

Requisitos: Flutter 3.50.2 ou superior, .NET SDK 10 e `curl`. Na raiz do projeto, execute `./start-local.sh` e abra **http://localhost:5080**. O script compila o app Flutter, inicia a API e abre o navegador; encerre com `Ctrl+C`.

## Apps instaláveis

- O Flutter gera um APK Android para instalação direta e um pacote ZIP Windows.
- O workflow `.github/workflows/build-apps.yml` compila e publica os dois artefatos na aba **Actions** do GitHub.
- Ambos apontam para a API Locaweb em `https://vps77056.publiccloud.com.br/api`.
- O APK atual é para testes por sideload; publicação na Play Store exige uma chave de assinatura própria.
- O Windows ZIP deve ser extraído antes de abrir `HomeDice.exe`.

## Deploy de teste (Netlify + VPS Locaweb)

- O frontend Flutter continua no Netlify; a API ASP.NET Core roda em Docker na VPS.
- O `compose.yaml` inicia a API e o Caddy, que fornece HTTPS para o domínio da API.
- Campanhas, contas, mapas e uploads persistem no volume do host montado em `/app/App_Data`. Faça backups desse diretório.
- Configure `API_DOMAIN`, `NETLIFY_ORIGIN`, `NETLIFY_CUSTOM_ORIGIN` e `APP_DATA_DIR` no `.env` da VPS com os valores reais.
- No Netlify, configure `API_BASE_URL` com a URL HTTPS da API terminada em `/api` e publique o site novamente.
- O guia detalhado, incluindo DNS, firewall e atualização, está em `deploy/locaweb/README.md`.

## Campanhas e acesso

- A conta HomeDice usa e-mail e senha, lista as campanhas vinculadas e permite retomá-las em outro dispositivo. As contas e campanhas ficam no armazenamento da API em `RpgTable.Api/App_Data`; em hospedagem, configure um disco persistente nesse caminho.
- Cadastro sem verificação de e-mail e recuperação de senha nesta primeira versão.
- O mestre cria uma campanha com nome, sistema e senha; o app gera um código de convite.
- Jogadores entram com o código e o próprio nome. Papel e permissões são validados pela API usando tokens.
- Um mestre pode criar diversas campanhas. Campanhas, participantes, fichas, mapas, músicas e documentos ficam separados.
- Os dados persistem em `RpgTable.Api/App_Data`; faça backup desse diretório.

## Funcionalidades

- Fichas de Ordem Paranormal, D&D 5e e sistemas configurados no Sindicato; criação/edição de personagens, NPCs e criaturas e importação genérica JSON/CSV/XML, além de link público do C.R.I.S.
- Biblioteca de personagens vinculada à conta HomeDice; o criador independente salva na conta e permite importar a ficha em campanhas.
- Fichas importadas da conta ficam vinculadas à origem: edições e PV na campanha sincronizam de volta. Ao levar o personagem para outra campanha, é criada uma cópia de linha do tempo; posição e visibilidade do token continuam por campanha.
- Fichas acessadas com clique direito ou toque prolongado no token. Jogadores veem a própria ficha e as que o mestre autorizar.
- Token com recorte manual e remoção simples de fundo branco/preto.
- Criador de mapas do mestre com móveis, rotação, tamanho, publicação e fog of war. A visão revelada acompanha e persiste por jogador.
- Fog of war com fumaça animada, revelação manual pelo mestre e áreas persistidas separadamente por jogador e cenário.
- Rastreador de combate no tabuleiro: iniciativa ordenada, rodada, turno ativo, ajuste manual e estado persistido da campanha.
- Música por campanha, com controles exclusivos do mestre, e voz P2P autenticada com ticket temporário.
- Cada jogador tem um caderno privado com autosave, tags e temas de fantasia, investigação e sci-fi. O Mestre cria handouts em rascunho, entrega para jogadores específicos ou para toda a mesa e escolhe se serão somente leitura ou editáveis.
- O Editor PDF continua disponível para o Mestre preparar e entregar PDFs estilizados; os jogadores podem baixar as cópias recebidas. A gaveta de documentos inclui notificações ao vivo por WebSocket.
- Addam fica desativado durante a fase de testes; a ficha da campanha mostra o aviso. O restante do app funciona normalmente.
- O visual HomeDice é o padrão do app. Em Configurações, cada usuário escolhe entre 20 cristais; a cor fica salva somente no próprio navegador/dispositivo.

### Tabuleiro, grade e pings

No tabuleiro, o clique do botão do meio cria um ping temporário compartilhado por 12 segundos; **Shift + botão do meio** fixa/remove um ping permanente no mesmo ponto. O mestre pode remover qualquer ping com o botão direito. Pings fora da área visível aparecem como indicadores direcionais na borda e entram no registro de atividade com o nome de quem os criou.

Movimentos de tokens são salvos pela API e enviados aos participantes da campanha em tempo real por WebSocket; a atualização periódica da sessão permanece como fallback.

O mestre também pode alternar **Grade Ativa/Grade Desativada** para todos; isso oculta apenas as linhas visuais, sem alterar a grade usada no tabuleiro.

O cinto de ferramentas no canto do tabuleiro abre as **Configurações de Grid** e a biblioteca de **Cenários**. Cenários importados preservam a imagem inteira, nome e resolução de célula; selecionar um cenário o centraliza no tabuleiro sem mover os tokens.

O mestre abre **Iniciativa e combate** no cinto de ferramentas para selecionar os tokens visíveis da cena, informar iniciativas, avançar os turnos e encerrar o combate. Os jogadores veem a ordem e o token ativo. Para editar a fog, use **Revelar área da fog** ou **Cobrir área com fog** e clique nos pontos do mapa.

## API

As rotas por campanha usam `/api/campaigns/{id}/...` e exigem o token da campanha. As rotas de demonstração abaixo continuam disponíveis para testes locais.

- `GET /health` — estado da API.
- `POST /api/accounts/register` / `POST /api/accounts/login` — criar conta HomeDice ou entrar com e-mail e senha.
- `GET /api/accounts/me` / `GET /api/accounts/campaigns` — consultar a conta e retomar campanhas vinculadas.
- `POST /api/accounts/logout` — encerrar a sessão HomeDice.
- `GET /api/session/demo` — sessão, participantes, personagens e atividade.
- `POST /api/session/demo/characters/{id}/move` — mover token. Exemplo de corpo:
  `{"role":"Mestre","playerName":"Você","x":40,"y":45}`
- `POST /api/session/demo/characters/import` — importar a ficha mapeada pelo assistente de importação.
- `GET /api/session/demo/characters/import/cris-preview?url={link}` — pré-visualizar uma ficha pública do C.R.I.S. pelo link.
- `POST /api/session/demo/roll` — rolar dados. Exemplo: `{"notation":"d20+3","playerName":"Mestre"}`.
- `POST /api/campaigns/{id}/combat/start` — mestre inicia combate com `{"sceneId":"scenario:ID","combatants":[{"characterId":"ID","initiative":15}]}`.
- `POST /api/campaigns/{id}/combat/next` — mestre avança para o próximo combatente e rodada.
- `PUT /api/campaigns/{id}/combat/initiative` — mestre ajusta iniciativa com `{"characterId":"ID","initiative":18}`.
- `DELETE /api/campaigns/{id}/combat` — mestre encerra o combate.
- `POST /api/campaigns/{id}/fog/reveals` — mestre revela/oculta um ponto para todos os jogadores; recebe `sceneId`, `x`, `y` e `isRevealed`.
- `GET /api/music` — biblioteca de MP3 da sessão.
- `POST /api/music/upload` — envia um MP3 (multipart `file`, até 50 MB).
- `GET /api/music/{id}/file` — áudio com suporte a streaming e seek.
- `GET /api/music/state` / `POST /api/music/state` — estado sincronizado e controles do mestre.
- `GET /api/session/demo/map` — mapa atual da sessão.
- `POST /api/session/demo/map/grid` — mestre compartilha a visibilidade e a resolução das linhas da grade.
- `POST /api/session/demo/map/upload` — mestre envia uma imagem PNG/JPG/WebP (até 20 MB).
- `GET /api/session/demo/map/image` — imagem compartilhada do mapa.
- `GET /api/map-editor/projects` / `POST /api/map-editor/projects` — listar e salvar mapas editáveis.
- `POST /api/map-editor/assets` — enviar assets do mapa (PNG, JPG, WebP ou GIF, até 20 MB).
- `GET /api/map-editor/scenarios` / `POST /api/map-editor/scenarios` — consultar e importar cenários com resolução de grade.
- `POST /api/map-editor/scenarios/{id}/use` / `DELETE /api/map-editor/scenarios/{id}` — selecionar ou excluir um cenário (mestre).
- `POST /api/map-editor/projects/{id}/publish` / `GET /api/map-editor/published` — publicar e obter o mapa da sessão.
- `POST /api/map-editor/published/elements/{id}/interact` — abrir portas ou controlar luzes durante a sessão.
- `POST /api/session/demo/map/pings` — cria um ping compartilhado; pings temporários expiram em 12 segundos e os permanentes podem ser alternados no mesmo local com Shift + clique do botão do meio.
- `DELETE /api/session/demo/map/pings/{id}` — remove um ping próprio ou, como mestre, qualquer ping.
- `GET /api/campaigns/{id}/documents/notes?folder=mine|received|drafts` — listar notas e handouts visíveis ao participante.
- `POST /api/campaigns/{id}/documents/notes` — criar página do caderno. Exemplo: `{"title":"Pista","content":"...","themeTemplate":"parchment","tags":["NPC","Pista"]}`.
- `PUT /api/campaigns/{id}/documents/notes/{documentId}` — autosave de conteúdo, tema e tags; respeita as permissões do documento.
- `POST /api/campaigns/{id}/documents/notes/{documentId}/deliver` — Mestre entrega com `{"recipients":["all"],"isReadOnly":true}` ou IDs de jogadores.
- `POST /api/campaigns/{id}/documents/notes/{documentId}/comments` — comentários privados à margem de um handout somente leitura.
- `POST /api/campaigns/{id}/documents/notifications-ticket` — emitir ticket WebSocket de uso único, válido por 2 minutos.
- `WS /ws/documents?ticket={ticket}` — notifica handouts novos com `type: handout-delivered`.
- `WS /ws/voice` — sinalização WebSocket para a chamada P2P da sessão de demonstração.
- `GET /openapi/v1.json` — descrição OpenAPI no ambiente de desenvolvimento.

## Editor PDF e Addam

O **Caderno & Handouts** é o editor Markdown leve dos jogadores e do Mestre, com autosave, checklist de missões, imagens, tags e temas de papel. O Mestre pode entregar páginas como somente leitura ou editáveis e receber confirmações/notificações em tempo real. O **Editor PDF** permanece como ferramenta separada para revisar e entregar PDFs da campanha.

O Addam está desligado por padrão durante os testes. Para reativá-lo depois, configure `Addam:Enabled=true` (ou `Addam__Enabled=true`) na API, compile o front com `--dart-define=ADDAM_ENABLED=true` e inicie o serviço.

O modelo de texto do Addam roda localmente via Ollama. Retratos são gerados pelo serviço de imagens configurado (Pollinations por padrão), exigindo internet e sujeitos ao limite do provedor. Não exponha as portas 8091 ou 11434 à internet.

## Observações

O editor altera os PDFs no navegador; arquivos enviados pelo mestre ficam no armazenamento local da API e são acessíveis aos destinatários autorizados. A remoção automática de fundo funciona melhor com fundos brancos ou pretos simples e pode precisar de recorte manual. A voz envia áudio diretamente entre navegadores; fora de `localhost`, exige HTTPS e redes restritivas podem precisar de TURN.
