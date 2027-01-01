#!/bin/bash
# Runs the syntax check, a few packaging checks and the simulated-API tests.
# Needs lua5.1 and luac5.1. By default they are taken from PATH; set LUA_BIN_DIR to use another folder
# (and LUA_LIB_DIR if that install needs a library path), e.g. a user-local unpacked lua5.1 package.
cd "$(dirname "$0")/.." || exit 1
B="${LUA_BIN_DIR:-$HOME/luatools/usr/bin}"
[ -x "$B/luac5.1" ] || B="$(dirname "$(command -v luac5.1)")"
export LD_LIBRARY_PATH="${LUA_LIB_DIR:-$HOME/luatools/usr/lib/x86_64-linux-gnu}:$LD_LIBRARY_PATH"
rc=0
for f in CrossRealmCrafters/*.lua; do "$B/luac5.1" -p "$f" && echo "syntax OK $f" || rc=1; done
# globals: the addon may only assign CrossRealmCrafters* and SLASH_CROSSREALMCRAFTERS* (anything else would leak into other addons' environment)
bad=$("$B/luac5.1" -l -p CrossRealmCrafters/*.lua | grep SETGLOBAL | sed 's/.*; //' | grep -v -E '^(CrossRealmCrafters|SLASH_CROSSREALMCRAFTERS)' | sort -u)
if [ -n "$bad" ]; then echo "FAIL assigned globals: $bad"; rc=1; else echo "globals OK (only CrossRealmCrafters*/SLASH_CROSSREALMCRAFTERS*)"; fi
# every .lua file of the addon is listed in the .toc (Minimap.lua included)
grep -qx "Minimap.lua" CrossRealmCrafters/CrossRealmCrafters.toc && echo "toc includes Minimap.lua OK" || { echo "FAIL: Minimap.lua is not in the .toc"; rc=1; }
for f in CrossRealmCrafters/*.lua; do grep -qx "$(basename "$f")" CrossRealmCrafters/CrossRealmCrafters.toc || { echo "FAIL: $f is not in the .toc"; rc=1; }; done
grep -q "^## Version: 2.0.0" CrossRealmCrafters/CrossRealmCrafters.toc && echo "version 2.0.0 OK" || { echo "FAIL: .toc version"; rc=1; }
# no protected frames: the window must open and close in combat
grep -qE "Secure[A-Za-z]*Template" CrossRealmCrafters/*.lua && { echo "FAIL: secure template in the addon"; rc=1; } || echo "no protected frames OK"
# publishing: .toc fields, license, packaging without tests and without debug-only code
for k in "Title: CrossRealm Crafters" "Notes:" "Notes-esES:" "Author: civanmoreno" "Interface: 16001" "X-Website: https://github.com/civanmoreno/crossrealm-crafters" "X-License: MIT"; do
  grep -q "^## $k" CrossRealmCrafters/CrossRealmCrafters.toc || { echo "FAIL: missing '## $k' in the .toc"; rc=1; }
done
for f in LICENSE README.md CHANGELOG.md .pkgmeta; do [ -f "$f" ] || { echo "FAIL: missing $f"; rc=1; }; done
grep -qx "package-as: CrossRealmCrafters" .pkgmeta && grep -q "tests" .pkgmeta && echo ".pkgmeta OK" || { echo "FAIL: .pkgmeta"; rc=1; }
grep -qE "Log\.lua|ns\.Log|CrossRealmCraftersDB\.diag|\"diag\"" CrossRealmCrafters/*.lua CrossRealmCrafters/CrossRealmCrafters.toc && { echo "FAIL: leftover logging/diagnostic code"; rc=1; } || echo "no leftover debug code OK"
# crafting icon (hammer and anvil) on the minimap button, the addon menu and the .toc
python3 -I tests/check_icon.py "$PWD/CrossRealmCrafters" || { echo "FAIL: addon icon"; rc=1; }
python3 -I tests/extract.py /tmp/t.lua "$PWD/CrossRealmCrafters" && "$B/lua5.1" /tmp/t.lua 2>&1 | tail -15
[ "${PIPESTATUS[0]}" -eq 0 ] || rc=1
# the two long ones at the same time
OUT="$(mktemp -d)"
"$B/lua5.1" tests/security.lua "$PWD/CrossRealmCrafters" >"$OUT/security" 2>&1 & P1=$!
"$B/lua5.1" tests/layout.lua "$PWD/CrossRealmCrafters" >"$OUT/layout" 2>&1 & P2=$!
wait "$P1"; R1=$?
wait "$P2"; R2=$?
tail -40 "$OUT/security"; cat "$OUT/layout"
rm -f "$OUT/security" "$OUT/layout"; rmdir "$OUT"
[ "$R1" -eq 0 ] || { echo "FAIL security tests"; rc=1; }
[ "$R2" -eq 0 ] || { echo "FAIL layout"; rc=1; }
exit $rc
