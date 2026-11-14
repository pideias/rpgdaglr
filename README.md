# Mesa RPG

Plataforma de mesa virtual em Flutter Web e ASP.NET Core, com identidade visual de fantasia para campanhas, personagens, mapas e documentos.

## Executar localmente (Windows)

Requisitos básicos: Flutter e .NET 10.

1. Execute `start-local.ps1` (ou `powershell -ExecutionPolicy Bypass -File .\start-local.ps1`).
2. Abra **http://localhost:5080**.
3. A API responde em **http://localhost:5080/health**.

O editor PDF já vem compilado. Para reconstruí-lo após alterar `pdf_editor`, instale Node.js 22.12+ e npm e execute `build-pdf-editor.ps1`.

## Campanhas e acesso

- O mestre cria uma campanha com nome, sistema e senha; o app gera um código de convite.
- Jogadores entram com o código e o próprio nome. Papel e permissões são validados pela API usando tokens.
- Um mestre pode criar diversas campanhas. Campanhas, participantes, fichas, mapas, músicas e documentos ficam separados.
- Os dados persistem em `RpgTable.Api/App_Data`; faça backup desse diretório.

## Funcionalidades

- Fichas de Ordem Paranormal, D&D 5e e sistemas configurados no Sindicato; criação/edição de personagens, NPCs e criaturas e importação JSON/CSV/C.R.I.S.
- Fichas acessadas com clique direito ou toque prolongado no token. Jogadores veem a própria ficha e as que o mestre autorizar.
- Token com recorte manual e remoção simples de fundo branco/preto.
- Criador de mapas do mestre com móveis, rotação, tamanho, publicação e fog of war. A visão revelada acompanha e persiste por jogador.
- Música por campanha, com controles exclusivos do mestre, e voz P2P autenticada com ticket temporário.
- O mestre entrega PDFs a um jogador ou a toda a mesa; cada pessoa baixa, edita e exporta arquivos no Editor PDF. Há também um modelo inicial de diário da aventura.
- Addam é um assistente de texto opcional para ideias de personagens, NPCs, criaturas e descrições visuais.

### Tabuleiro, grade e pings

No tabuleiro, o clique do botão do meio cria um ping temporário compartilhado por 12 segundos; **Shift + botão do meio** fixa/remove um ping permanente no mesmo ponto. O mestre pode remover qualquer ping com o botão direito. Pings fora da área visível aparecem como indicadores direcionais na borda e entram no registro de atividade com o nome de quem os criou.

O mestre também pode alternar **Grade Ativa/Grade Desativada** para todos; isso oculta apenas as linhas visuais, sem alterar a grade usada no tabuleiro.

O cinto de ferramentas no canto do tabuleiro abre as **Configurações de Grid** e a biblioteca de **Cenários**. Cenários importados preservam a imagem inteira, nome e resolução de célula; selecionar um cenário o centraliza no tabuleiro sem mover os tokens.

## API

As rotas por campanha usam `/api/campaigns/{id}/...` e exigem o token da campanha. As rotas de demonstração abaixo continuam disponíveis para testes locais.

- `GET /health` — estado da API.
- `GET /api/session/demo` — sessão, participantes, personagens e atividade.
- `POST /api/session/demo/characters/{id}/move` — mover token. Exemplo de corpo:
  `{"role":"Mestre","playerName":"Você","x":40,"y":45}`
- `POST /api/session/demo/characters/import` — importar a ficha mapeada pelo assistente de importação.
- `GET /api/session/demo/characters/import/cris-preview?url={link}` — pré-visualizar uma ficha pública do C.R.I.S. pelo link.
- `POST /api/session/demo/roll` — rolar dados. Exemplo: `{"notation":"d20+3","playerName":"Mestre"}`.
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
- `WS /ws/voice` — sinalização WebSocket para a chamada P2P da sessão de demonstração.
- `GET /openapi/v1.json` — descrição OpenAPI no ambiente de desenvolvimento.

## Editor PDF e Addam

`pdf_editor` contém somente a ferramenta de edição de PDF reaproveitada de `Kaiofreire4/editor-de-pdf-`; login próprio, Word, conversor, organizador, visualizador e API extra foram deixados de fora. O editor abre em **Documentos PDF**, processa arquivos no navegador e separa os PDFs locais por campanha e participante.

O Addam enviado usa um modelo de texto local via Ollama. Para iniciá-lo, instale Python 3.10+ e Ollama, baixe `qwen2.5:0.5b` e execute `start-addam.ps1`. O serviço pode ficar desligado sem afetar o restante do app.

O Addam atual escreve descrições e prompts, mas ainda não gera imagens. Não exponha as portas 8091 ou 11434 à internet.

## Observações

O editor altera os PDFs no navegador; arquivos enviados pelo mestre ficam no armazenamento local da API e são acessíveis aos destinatários autorizados. A remoção automática de fundo funciona melhor com fundos brancos ou pretos simples e pode precisar de recorte manual. A voz envia áudio diretamente entre navegadores; fora de `localhost`, exige HTTPS e redes restritivas podem precisar de TURN.
