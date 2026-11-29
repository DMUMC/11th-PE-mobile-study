#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
flutter pub get
flutter analyze
flutter test test/week09/view_models_test.dart test/week09/api_test.dart
flutter test --update-goldens test/week09/screenshots_test.dart
