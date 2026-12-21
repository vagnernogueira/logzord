#!/bin/sh
set -eu
url="http://127.0.0.1:$1"
curl -fsS --retry 15 --retry-delay 1 --retry-all-errors --max-time 3 "$url/api/config" |
  node -e 'const { pageLines } = JSON.parse(require("fs").readFileSync(0)); if (!(pageLines > 0)) process.exit(1); console.log("API OK", { pageLines })'
curl -fsS --max-time 3 "$url/" | grep -q 'id="app"'
echo "SPA OK"
