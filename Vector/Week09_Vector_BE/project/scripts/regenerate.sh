#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
if [[ ! -f node_modules/typescript/lib/_tsc.js ]]; then npm ci --no-audit --no-fund; fi
npm run build
node work/rebuild-evidence.cjs
python3 scripts/render_evidence.py
