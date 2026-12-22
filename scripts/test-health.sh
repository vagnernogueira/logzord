#!/bin/sh
# Regressão de scripts/health.sh sem Node no PATH: um curl falso serve as respostas.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/logzord-health.XXXXXX")
trap 'rm -rf "$work"' EXIT
bin="$work/bin"
mkdir -p "$bin"
for tool in sh jq grep cat; do
  ln -s "$(command -v "$tool")" "$bin/$tool"
done
cat > "$bin/curl" <<'CURL'
#!/bin/sh
for arg do url=$arg; done
echo "$*" >> "$FAKE/calls"
case $url in */api/config) name=config ;; *) name=spa ;; esac
code=$(cat "$FAKE/$name.code")
[ "$code" = 0 ] || { echo "curl: (22) The requested URL returned error: 500" >&2; exit "$code"; }
cat "$FAKE/$name.body"
CURL
chmod +x "$bin/curl"
export FAKE="$work"
spa_ok='<!DOCTYPE html><div id="app"></div>'
failures=0

check() { # nome, resultado esperado (ok|fail), código e corpo da API, código e corpo da SPA
  printf '%s' "$3" > "$work/config.code"
  printf '%s' "$4" > "$work/config.body"
  printf '%s' "$5" > "$work/spa.code"
  printf '%s' "$6" > "$work/spa.body"
  : > "$work/calls"
  if PATH="$bin" sh "$root/scripts/health.sh" 3001 > "$work/out" 2>&1; then got=ok; else got=fail; fi
  if [ "$got" = "$2" ]; then echo "ok - $1"; else echo "FALHA - $1 (esperado $2, obtido $got)"; cat "$work/out"; failures=$((failures + 1)); fi
}

if PATH="$bin" command -v node >/dev/null 2>&1; then echo "node não deveria estar no PATH" >&2; exit 1; fi

check "sucesso" ok 0 '{"pageLines":50}' 0 "$spa_ok"
grep -q 'API OK pageLines=50' "$work/out" || { echo "FALHA - saída de sucesso"; failures=$((failures + 1)); }
grep -q -- '--retry 15 --retry-delay 1 --retry-all-errors --max-time 3 http://127.0.0.1:3001/api/config' "$work/calls" ||
  { echo "FALHA - tentativas e timeout da API"; failures=$((failures + 1)); }
grep -q -- '--max-time 3 http://127.0.0.1:3001/$' "$work/calls" || { echo "FALHA - timeout da SPA"; failures=$((failures + 1)); }
check "HTTP de erro na API" fail 22 '' 0 "$spa_ok"
check "resposta vazia" fail 0 '' 0 "$spa_ok"
check "JSON malformado" fail 0 '{"pageLines":' 0 "$spa_ok"
check "mais de um documento JSON" fail 0 '{"pageLines":50}{"pageLines":50}' 0 "$spa_ok"
check "pageLines ausente" fail 0 '{}' 0 "$spa_ok"
check "pageLines zero" fail 0 '{"pageLines":0}' 0 "$spa_ok"
check "pageLines negativo" fail 0 '{"pageLines":-1}' 0 "$spa_ok"
check "pageLines como string" fail 0 '{"pageLines":"50"}' 0 "$spa_ok"
check "pageLines nulo" fail 0 '{"pageLines":null}' 0 "$spa_ok"
check "HTTP de erro na SPA" fail 0 '{"pageLines":50}' 22 ''
check "SPA sem marcador" fail 0 '{"pageLines":50}' 0 '<html>outra página</html>'

[ "$failures" -eq 0 ] || { echo "$failures falha(s)" >&2; exit 1; }
echo "health.sh: todos os casos passaram"
