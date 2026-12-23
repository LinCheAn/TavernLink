#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p work/cache build
stage=$(mktemp -d work/stage.XXXXXX)
app="$stage/TavernLink.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$stage/install" "$stage/remove" "$stage/patch"
cp Info.plist "$app/Contents/"
cp icon/AppIcon.icns "$app/Contents/Resources/"
swiftc -module-cache-path work/cache main.swift -o "$app/Contents/MacOS/TavernLink"
codesign --force --options runtime --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/TavernLink" --test
hash=$(codesign -dv --verbose=4 "$app" 2>&1 | sed -n 's/^CDHash=//p')
test "${#hash}" = 40
clang -Wall -Werror -fobjc-arc -framework Foundation -framework Security -DCLIENT_HASH=\"$hash\" daemon.m -o "$stage/install/listener"
codesign --force --options runtime --sign - "$stage/install/listener"
ditto -c -k --norsrc --keepParent "$app" "$stage/install/app.zip"
# Only the zipped copy is packaged; a loose .app would show up as a duplicate in Spotlight.
rm -r "$app"
cp install/*.plist "$stage/install/"
perl -c helper.pl
for item in install patch remove; do
    bash -n "$item/postinstall"
    /usr/bin/install -m 755 "$item/postinstall" "$stage/$item/postinstall"
    if [ "$item" != remove ]; then cp helper.pl "$stage/$item/pulse.pl"; fi
    pkgbuild --nopayload --scripts "$stage/$item" --identifier "local.tavernlink.$item" --version 0.3.1 "build/TavernLink-$item-0.3.1-$(uname -m).pkg"
done
