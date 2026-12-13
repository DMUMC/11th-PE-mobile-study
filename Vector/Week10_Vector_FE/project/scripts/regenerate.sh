#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
flutter_executable="${FLUTTER_BIN:-$(command -v flutter)}"
flutter_sdk="${flutter_executable:A:h:h}"
engine="$flutter_sdk/bin/cache/artifacts/engine/darwin-x64"
if [[ ! -f .dart_tool/package_config.json ]]; then "$flutter_executable" --no-version-check pub get; fi
"$flutter_executable" --no-version-check analyze --no-pub
"$flutter_executable" --no-version-check build bundle --no-pub --target-platform darwin --target tool/rebuild_evidence.dart --asset-dir build/evidence_assets
"$engine/flutter_tester" --run-forever --disable-vm-service --enable-software-rendering --flutter-assets-dir=build/evidence_assets --icu-data-file-path="$engine/icudtl.dat" build/evidence_assets/kernel_blob.bin
