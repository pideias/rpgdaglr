# Mesa — protótipo de tabuleiro RPG

MVP baseado em `PLANEJAMENTO.md` e nas versões beta do Sindicato, feito com Flutter Web e ASP.NET Core. A mesa de demonstração inclui mapa com tokens arrastáveis, fichas resumidas, rolagem de dados e atividade da sessão. O criador modular do Sindicato está disponível em `/sindicato`.

## Rodar para testar (Windows)

Pré-requisitos: Flutter e .NET 10 instalados.

1. Execute `start-local.ps1` (se o PowerShell bloquear scripts, use `powershell -ExecutionPolicy Bypass -File .\start-local.ps1`).
2. O script compila o Flutter Web, inicia a API e abre **http://localhost:5080**.
3. A API e a interface ficam no mesmo endereço; teste a saúde em **http://localhost:5080/health**.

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
- `POST /api/session/demo/roll` — rolar dados. Exemplo: `{"notation":"d20+3","playerName":"Mestre"}`.
- `GET /openapi/v1.json` — descrição OpenAPI no ambiente de desenvolvimento.

## Criador Sindicato

Em **http://localhost:5080/sindicato** dá para criar um sistema, selecionar módulos, configurar atributos e distribuição, cadastrar raças/classes/habilidades e pré-visualizar a ficha. A configuração do Sindicato é salva no `localStorage` do navegador, como na referência HTML; ainda não é compartilhada pela API.

## Limites deste protótipo

Os dados são mantidos em memória e voltam ao padrão quando a API reinicia. A interface atualiza a sessão a cada 4 segundos. O seletor Mestre/Jogador e as permissões são apenas demonstrativos (não há login); armazenamento persistente, convites reais, áudio sincronizado, sistemas/fichas configuráveis e voz ainda não foram implementados.
