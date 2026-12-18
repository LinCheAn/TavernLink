#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d /private/tmp/tavern.XXXXXX)
trap 'if [ -n "${pid:-}" ]; then kill "$pid" || true; fi' EXIT
sed "s|/var/run/local.tavernlink.sock|$tmp/socket|;s/uid==0/uid==$(id -u)/" main.swift > "$tmp/main.swift"
swiftc -module-cache-path work/cache "$tmp/main.swift" -o "$tmp/client"
codesign --force --options runtime --sign - "$tmp/client"
hash=$(codesign -dv --verbose=4 "$tmp/client" 2>&1 | sed -n 's/^CDHash=//p')
clang -Wall -Werror -fobjc-arc -framework Foundation -framework Security -DTESTING -DSOCKET_PATH=\"$tmp/socket\" -DSCRIPT=\"$PWD/helper.pl\" -DCLIENT_HASH=\"$hash\" daemon.m -o "$tmp/service"
"$tmp/service" "$(id -u)" &
pid=$!
sleep 1
python3 - "$tmp/socket" <<'PY'
import sys,socket
s=socket.socket(socket.AF_UNIX)
s.settimeout(3)
s.connect(sys.argv[1])
assert not s.recv(32)
print("untrusted client rejected")
PY
"$tmp/client" --check-service
"$tmp/client" --check-service
