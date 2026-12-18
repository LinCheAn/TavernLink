#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=build/TavernLink.app
mkdir -p "$app/Contents/MacOS" work
{ echo 'let helper = #"""'; cat helper.pl; echo '"""#'; } > work/Embedded.swift
cp Info.plist "$app/Contents/"
swiftc -module-cache-path work/cache main.swift work/Embedded.swift -o "$app/Contents/MacOS/TavernLink"
codesign --force --sign - "$app"
