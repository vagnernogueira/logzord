#!/bin/sh
# Requer curl e jq; não depende de Node no PATH do host.
set -eu
url="http://127.0.0.1:$1"
if ! body=$(curl -fsS --retry 15 --retry-delay 1 --retry-all-errors --max-time 3 "$url/api/config"); then
  echo "API falhou: $url/api/config" >&2
  exit 1
fi
# Exatamente um documento JSON com pageLines numérico e positivo (o backend sempre serializa inteiro).
if ! pageLines=$(printf '%s' "$body" | jq -se -r 'if length == 1 and (.[0].pageLines | type == "number" and . > 0) then .[0].pageLines else false end' 2>/dev/null); then
  echo "API inválida: pageLines ausente, não numérico ou não positivo" >&2
  exit 1
fi
echo "API OK pageLines=$pageLines"
if ! spa=$(curl -fsS --max-time 3 "$url/"); then
  echo "SPA falhou: $url/" >&2
  exit 1
fi
if ! printf '%s' "$spa" | grep -q 'id="app"'; then
  echo "SPA inválida: marcador id=\"app\" ausente" >&2
  exit 1
fi
echo "SPA OK"
