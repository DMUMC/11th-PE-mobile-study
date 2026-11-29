#!/bin/zsh
# macOS headless runner: real Flutter engine + test_api, with no VM-service socket.
set -euo pipefail
cd "${0:A:h}/.."
flutter_executable="${FLUTTER_BIN:-$(command -v flutter)}"
flutter_sdk="${flutter_executable:A:h:h}"
flutter_engine="$flutter_sdk/bin/cache/artifacts/engine/darwin-x64"
if [[ ! -f .dart_tool/package_config.json ]]; then
  "$flutter_executable" --no-version-check pub get
fi
"$flutter_executable" --no-version-check analyze --no-pub
"$flutter_executable" --no-version-check build bundle --no-pub --target-platform darwin --target tool/run_tests.dart --asset-dir build/test_assets
FLUTTER_TEST=true FLUTTER_ROOT="$flutter_sdk" "$flutter_engine/flutter_tester" \
  --run-forever --disable-vm-service --enable-software-rendering \
  --flutter-assets-dir=build/test_assets \
  --icu-data-file-path="$flutter_engine/icudtl.dat" build/test_assets/kernel_blob.bin
