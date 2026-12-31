#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
config=$1
dest=$2
name=Abacus
identity=com.mingyexia.abacus
flags=(--configuration "$config")
if [[ "$config" == ui ]]; then
    name="Abacus UI Tests"
    identity+=.uitests
    config=debug
    flags=(--configuration "$config" --scratch-path .build/ui -Xswiftc -DABACUS_UI_TEST)
elif [[ "$config" == debug ]]; then
    name="Abacus Dev"
    identity+=.dev
fi
swift build "${flags[@]}" --product AbacusApp
bin=$(swift build "${flags[@]}" --show-bin-path)
mkdir -p "$dest"
stage=$(mktemp -d "$dest/.package.XXXXXX")
app="$stage/$name.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$bin/AbacusApp" "$contents/MacOS/AbacusApp"
cp -R "$bin/GRDB_GRDB.bundle" "$contents/Resources/"
plist="$contents/Info.plist"
plutil -create xml1 "$plist"
property() { plutil -insert "$1" -string "$2" "$plist"; }
property CFBundleExecutable AbacusApp
property CFBundleIdentifier "$identity"
property CFBundleName "$name"
property CFBundleDisplayName "$name"
property CFBundlePackageType APPL
property CFBundleShortVersionString 0.1.0
property CFBundleVersion 1
property CFBundleIconFile Abacus.icns
property LSMinimumSystemVersion 15.0
if [[ "$config" == debug ]]; then
    branch=$(git branch --show-current)
    revision="${branch:-detached} · $(git rev-parse --short HEAD)"
    if [[ -n "$(git status --porcelain)" ]]; then revision+=" · local changes"; fi
    property DevRevision "$revision"
fi
swift scripts/Icon.swift "$stage/Abacus.iconset" "$config"
iconutil -c icns "$stage/Abacus.iconset" -o "$contents/Resources/Abacus.icns"
codesign --force --sign - --entitlements scripts/Abacus.entitlements "$app"
codesign --verify --strict "$app"
codesign -d --entitlements - "$app" > "$stage/signed.plist"
[[ "$(plutil -extract com\\.apple\\.security\\.app-sandbox raw "$stage/signed.plist")" == true ]]
if grep -q 'com.apple.security.network' "$stage/signed.plist"; then exit 1; fi
# Replace only the staged bundle after all build and signing checks succeed.
if [[ -e "$dest/$name.app" ]]; then mv "$dest/$name.app" "$stage/previous.app"; fi
mv "$app" "$dest/"
rm -rf -- "$stage"
echo "Built $dest/$name.app"
