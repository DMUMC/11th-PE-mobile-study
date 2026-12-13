#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p ../verification
npm run build > ../verification/build.log 2>&1
npm test -- --runInBand test/workbook.unit.spec.ts test/workbook.integration.spec.ts > ../verification/week09-tests.log 2>&1
npm test -- --runInBand test/production-config.spec.ts > ../verification/production-config-tests.log 2>&1
node work/verify-week10.cjs > ../verification/smoke.log 2>&1
cat ../verification/smoke.log
