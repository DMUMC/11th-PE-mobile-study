#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
if [[ ! -f node_modules/typescript/lib/_tsc.js ]]; then npm ci --no-audit --no-fund; fi
npm --prefix tools/swagger install --no-audit --no-fund
node work/capture-swagger.cjs
