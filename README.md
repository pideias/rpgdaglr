# Mesa — protótipo de tabuleiro RPG

MVP baseado em `PLANEJAMENTO.md` e nas versões beta do Sindicato, feito com Flutter Web e ASP.NET Core. A mesa de demonstração inclui mapa com tokens arrastáveis, fichas resumidas, rolagem de dados e atividade da sessão. O criador modular do Sindicato está disponível em `/sindicato`.

## Rodar para testar (Windows)

Pré-requisitos: Flutter e .NET 10 instalados.

1. Execute `start-local.ps1` (se o PowerShell bloquear scripts, use `powershell -ExecutionPolicy Bypass -File .\start-local.ps1`).
2. O script compila o Flutter Web, inicia a API e abre **http://localhost:5080**.
3. A API e a interface ficam no mesmo endereço; teste a saúde em **http://localhost:5080/health**.
4. Para outros dispositivos na mesma rede, abra `http://<IP-local-do-computador>:5080` (pode ser necessário liberar a porta 5080 no Firewall do Windows).

Também é possível iniciar manualmente em dois terminais:

```powershell
cd rpg_table_app
flutter build web
```

```powershell
cd ..\RpgTable.Api
dotnet run --urls http://localhost:5080
```

## APIs disponíveis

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

O **Criador de mapas** fica na tela inicial, fora da sessão. Ele salva projetos no servidor, aceita fundos e assets animados (GIF), tem objetos prontos, desenho de estradas e permite publicar um mapa para o grupo. Na sessão, qualquer jogador pode abrir portas; luzes ficam sob controle do mestre.

No tabuleiro, o clique do botão do meio cria um ping temporário compartilhado por 12 segundos; **Shift + botão do meio** fixa/remove um ping permanente no mesmo ponto. O mestre pode remover qualquer ping com o botão direito. Pings fora da área visível aparecem como indicadores direcionais na borda e entram no registro de atividade com o nome de quem os criou.

O mestre também pode alternar **Grade Ativa/Grade Desativada** para todos; isso oculta apenas as linhas visuais, sem alterar a grade usada no tabuleiro.

O cinto de ferramentas no canto do tabuleiro abre as **Configurações de Grid** e a biblioteca de **Cenários**. Cenários importados preservam a imagem inteira, nome e resolução de célula; selecionar um cenário o centraliza no tabuleiro sem mover os tokens.

## Criador Sindicato

Em **http://localhost:5080/sindicato** dá para criar um sistema, selecionar módulos, configurar atributos e distribuição, cadastrar raças/classes/habilidades e pré-visualizar a ficha. A configuração do Sindicato é salva no `localStorage` do navegador, como na referência HTML; ainda não é compartilhada pela API.

Na tela **Personagens**, cole um link público do C.R.I.S. para buscar os dados da ficha; também aceita JSON ou CSV exportado por outros sites (ou dados colados). Os campos originais são preservados na ficha. A importação por link do C.R.I.S. só acessa fichas públicas; sites que exigem login ou só oferecem PDF precisam de integração específica.

## Limites deste protótipo

Os dados da sessão ficam em memória e voltam ao padrão quando a API reinicia. As músicas e o mapa enviado ficam no disco local. A voz usa P2P: o servidor só troca sinalização, não o áudio; isso ainda consome microfone, rede e upload de cada dispositivo. No navegador, fora de `localhost`, a chamada exige HTTPS. STUN está configurado para testes; redes restritivas podem exigir TURN. O seletor Mestre/Jogador e a sala ainda são demonstrativos, sem login/autorização real.
