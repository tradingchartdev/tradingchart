#!/bin/sh
# Builds the whole site and puts it on https://flutter.tradingchart.dev.
# WRANGLER: another way to start wrangler than npx.
set -e
cd "$(dirname "$0")/.."
flutter analyze
flutter test
flutter build web --base-href /live/
node tool/shots.mjs
dart run tool/build.dart
${WRANGLER:-npx wrangler} deploy
