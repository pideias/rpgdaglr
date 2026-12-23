# Memória do projeto — RPG da GLR

## Produto
Mesa virtual de RPG com campanhas, personagens, mapas, documentos e ferramentas de sessão. Interface Flutter Web; API ASP.NET Core; execução local em Linux via `./start-local.sh`.

## Arquitetura e dados
- Frontend: `rpg_table_app/`.
- API, controllers, modelos e serviços: `RpgTable.Api/`.
- Dados de campanha persistidos pela API em `RpgTable.Api/App_Data` (em deploy, volume em `/app/App_Data`).
- Addam é um serviço local opcional em `AddamPython/`, baseado em Ollama; não confundir com integração de IA hospedada.

## Funcionalidades de campanha
Campanhas isoladas, acesso por conta/convite, fichas, mapas e editor, fog of war, combate/iniciativa, música, voz, caderno privado, handouts e documentos.
- Ficha guiada de Ordem mantém opções do livro-base e suplementos como *Sobrevivendo ao Horror*, com suporte a habilidades adicionadas manualmente e carga ajustável.
- Ficha de Ordem aceita classe, trilha e origem em texto livre, além de limites manuais de recursos e PE por turno; os campos estruturados devem preservar valores personalizados.
- Fichas de Ordem podem armazenar rituais homebrew e relatórios de missão. A conta HomeDice mantém personagens reutilizáveis; ao vinculá-los a outra campanha, cria uma ramificação vinculada à campanha.
- Fichas de campanha distinguem personagem, NPC e criatura; o perfil de criatura usa campos próprios para ameaça, elemento, VD, defesas, resistências, ações e enigma do medo.
- O construtor de Ordem oferece busca de habilidades e inventário, filtros de rituais por elemento/círculo/custo base e campos para descrições Discente/Verdadeiro em rituais personalizados.
- A conversão legada de fichas C.R.I.S. separa poderes de origem, habilidades de classe e poderes paranormais e preserva descrições importadas de poderes e rituais na ficha rica.

## Referências de Ordem Paranormal
Os livros, PDFs, ZIPs e digitalizações ficam em `referencias-ordem-paranormal/`. Consultar somente a fonte/página necessária para cada pergunta; não enviar a coleção inteira ao modelo. Para regras/lore, usar a skill `ordem-paranormal-rpg`.

## Operação
- Início local Linux: `./start-local.sh`.
- API local: `http://localhost:5080/health`.
- Deploy: frontend Netlify e API .NET em Docker na VPS; detalhes em `deploy/locaweb/README.md`.

## Regra de manutenção desta memória
Manter este arquivo curto e estável. Acrescentar apenas decisões e fatos duradouros que evitem redescoberta em tarefas futuras; não registrar conversas completas, credenciais ou dados pessoais.
