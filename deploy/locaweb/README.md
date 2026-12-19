# Deploy da API na VPS Locaweb

Este deploy mantém o frontend Flutter no Netlify e roda a API ASP.NET Core em
um único container Docker na VPS. Campanhas, contas, mapas e uploads ficam no
volume persistente montado em `/app/App_Data`.

## 1. Preparar a VPS

Na Locaweb, escolha uma VPS Linux (Ubuntu 24.04 recomendado). Use a imagem
Docker, se disponível, ou instale Docker Engine e Docker Compose.

Libere no firewall da VPS:

- `22/tcp` para SSH (idealmente restrito ao seu IP);
- `80/tcp` e `443/tcp` para o Caddy e HTTPS.

Não exponha a porta `10000` publicamente: ela é usada somente entre os
containers da API e do Caddy.

## 2. Domínio da API

A VPS da Locaweb já tem o hostname `vps77056.publiccloud.com.br`, resolvendo
para `191.252.240.205`. Vamos usá-lo inicialmente. O Caddy solicita e renova
o certificado HTTPS automaticamente. Se depois você tiver um domínio próprio,
crie um registro DNS `A` para o IP da VPS e troque `API_DOMAIN` no `.env`.

## 3. Baixar e configurar o projeto

Conecte-se por SSH e clone a branch `main`:

```bash
git clone --branch main https://github.com/pideias/rpgdaglr.git
cd rpgdaglr
cp .env.example .env
```

Edite `.env`:

```dotenv
API_DOMAIN=vps77056.publiccloud.com.br
NETLIFY_ORIGIN=https://homedice.netlify.app
NETLIFY_CUSTOM_ORIGIN=https://homedice.netlify.app
APP_DATA_DIR=/opt/homedice/App_Data
```

Use somente as origens reais do site, sem barra final. Crie o diretório
persistente antes de iniciar:

```bash
sudo mkdir -p /opt/homedice/App_Data
```

O `.env` contém configuração local e não deve ser enviado ao Git.

## 4. Iniciar e conferir

Na raiz do repositório:

```bash
docker compose up -d --build
docker compose ps
docker compose logs -f api caddy
```

Confirme a API:

```bash
curl https://vps77056.publiccloud.com.br/health
```

Ela deve responder com `{"status":"ok","app":"RPG Table API"}`.

## 5. Conectar o frontend Netlify

No Netlify, defina a variável de ambiente:

```text
API_BASE_URL=https://vps77056.publiccloud.com.br/api
```

Faça um novo deploy do site. A API já inclui o domínio configurado em
`NETLIFY_ORIGIN` nas origens CORS permitidas.

## 6. Atualizar e fazer backup

Para atualizar a API:

```bash
git pull
docker compose up -d --build
```

Os dados ficam em `APP_DATA_DIR`, fora do container. Faça backups regulares e
copie-os também para outro lugar; um backup guardado apenas na mesma VPS não
protege contra perda do servidor ou do disco.

Esta versão usa arquivos JSON locais e foi configurada para **uma instância da
API**. Não escale o serviço para vários containers sem antes migrar o estado
para um banco de dados compartilhado.
