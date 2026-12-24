#!/bin/bash
# Packs magisk/ with the already built APK into build/oneOS_Hvac.zip and writes build/update.json.
# CI attaches both files to the GitHub release tagged v<version from magisk/module.prop>.
set -euo pipefail
cd "$(dirname "$0")"

[ -f magisk/system/app/oneOS_Hvac/oneOS_Hvac.apk ] || { echo "No APK in magisk/system/app/oneOS_Hvac/"; exit 1; }
VERSION=$(sed -n 's/^version=//p' magisk/module.prop)
VERSION_CODE=$(sed -n 's/^versionCode=//p' magisk/module.prop)
REPO=Schum-io/Geely_Monjaro_oneOS_Hvac

mkdir -p build
rm -f build/oneOS_Hvac.zip
(cd magisk && zip -qr ../build/oneOS_Hvac.zip META-INF module.prop customize.sh system -x '*.DS_Store')
cat > build/update.json <<EOF
{
  "version": "$VERSION",
  "versionCode": $VERSION_CODE,
  "zipUrl": "https://github.com/$REPO/releases/download/v$VERSION/oneOS_Hvac.zip",
  "changelog": "https://raw.githubusercontent.com/$REPO/main/CHANGELOG.md"
}
EOF
echo "Magisk module $VERSION: build/oneOS_Hvac.zip, build/update.json"
