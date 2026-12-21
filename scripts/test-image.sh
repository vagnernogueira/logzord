#!/bin/sh
set -eu
engine=$CONTAINER_ENGINE
id=$("$engine" run -d --pull=never -p 127.0.0.1::3001 "$1")
trap '"$engine" rm -f "$id" >/dev/null' EXIT
port=$("$engine" port "$id" 3001/tcp)
sh scripts/health.sh "${port##*:}"
test "$("$engine" exec "$id" node -p "require('/app/package.json').version")" = "$2"
expected=$(node -p 'require("./delivery.json").nodeVersion.split(".").slice(0,2).join(".")')
test "$("$engine" exec "$id" node -p 'process.versions.node.split(".").slice(0,2).join(".")')" = "$expected"
