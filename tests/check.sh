#!/bin/bash
# Comprueba sintaxis y ejecuta las pruebas con lua5.1 de ~/luatools (sin lupa).
cd "$(dirname "$0")/.." || exit 1
B="$HOME/luatools/usr/bin"
export LD_LIBRARY_PATH="$HOME/luatools/usr/lib/x86_64-linux-gnu"
for f in Recetario/*.lua; do "$B/luac5.1" -p "$f" && echo "sintaxis OK $f"; done
python3 -I tests/extract.py /tmp/t.lua "$PWD/Recetario" && "$B/lua5.1" /tmp/t.lua 2>&1 | tail -15
