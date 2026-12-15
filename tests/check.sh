#!/bin/bash
# Comprueba sintaxis, globales asignados y ejecuta las pruebas con lua5.1 de ~/luatools (sin lupa).
cd "$(dirname "$0")/.." || exit 1
B="$HOME/luatools/usr/bin"
export LD_LIBRARY_PATH="$HOME/luatools/usr/lib/x86_64-linux-gnu"
rc=0
for f in Recetario/*.lua; do "$B/luac5.1" -p "$f" && echo "sintaxis OK $f" || rc=1; done
# globales: el addon solo puede asignar Recetario* y SLASH_RECETARIO* (si no, se filtraría al entorno de otros addons)
bad=$("$B/luac5.1" -l -p Recetario/*.lua | grep SETGLOBAL | sed 's/.*; //' | grep -v -E '^(Recetario|SLASH_RECETARIO)' | sort -u)
if [ -n "$bad" ]; then echo "FALLO globales asignados: $bad"; rc=1; else echo "globales OK (solo Recetario*/SLASH_RECETARIO*)"; fi
python3 -I tests/extract.py /tmp/t.lua "$PWD/Recetario" && "$B/lua5.1" /tmp/t.lua 2>&1 | tail -15
[ "${PIPESTATUS[0]}" -eq 0 ] || rc=1
"$B/lua5.1" tests/security.lua "$PWD/Recetario" 2>&1 | tail -40
[ "${PIPESTATUS[0]}" -eq 0 ] || { echo "FALLO pruebas de seguridad"; rc=1; }
exit $rc
