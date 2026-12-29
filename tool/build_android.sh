#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
flutter pub get
flutter test --no-pub
flutter build apk --release --split-per-abi --no-pub
for arch in armeabi-v7a arm64-v8a x86_64; do
  apk="build/app/outputs/flutter-apk/app-$arch-release.apk"
  test -s "$apk"
  wc -c "$apk"
done
