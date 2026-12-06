#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tools="${HOME}/.local/share/rpgdaglr"

if [[ -x "$tools/flutter/bin/flutter" ]]; then
  export PATH="$tools/flutter/bin:$PATH"
fi
if [[ -x "$tools/dotnet/dotnet" ]]; then
  export DOTNET_ROOT="$tools/dotnet"
  export PATH="$tools/dotnet:$PATH"
fi

command -v flutter >/dev/null || {
  echo "Flutter não encontrado. Instale o Flutter 3.50.2 ou superior." >&2
  exit 1
}
command -v dotnet >/dev/null || {
  echo ".NET SDK 10 não encontrado." >&2
  exit 1
}

echo "Compilando o aplicativo Flutter para Web..."
(
  cd "$root/rpg_table_app"
  flutter build web --release
)

api_pid=""
cleanup() {
  if [[ -n "$api_pid" ]] && kill -0 "$api_pid" 2>/dev/null; then
    kill "$api_pid"
    wait "$api_pid" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

(
  cd "$root/RpgTable.Api"
  dotnet run --no-launch-profile --project RpgTable.Api.csproj --urls http://127.0.0.1:5080
) &
api_pid=$!

ready=false
for _ in $(seq 1 60); do
  if curl --silent --fail http://127.0.0.1:5080/health >/dev/null; then
    ready=true
    break
  fi
  if ! kill -0 "$api_pid" 2>/dev/null; then
    wait "$api_pid"
    exit 1
  fi
  sleep 1
done

if [[ "$ready" != true ]]; then
  echo "A API não iniciou. Consulte as mensagens acima." >&2
  exit 1
fi

echo "Aplicativo: http://localhost:5080"
echo "API:       http://localhost:5080/health"
if command -v xdg-open >/dev/null; then
  xdg-open http://localhost:5080 >/dev/null 2>&1 || true
fi

wait "$api_pid"
