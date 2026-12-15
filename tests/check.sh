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
# (v0.12.1) botón del minimapa: el .toc carga Minimap.lua y todos los archivos .lua del addon están en el .toc
grep -qx "Minimap.lua" Recetario/Recetario.toc && echo "toc incluye Minimap.lua OK" || { echo "FALLO: Minimap.lua no está en el .toc"; rc=1; }
for f in Recetario/*.lua; do grep -qx "$(basename "$f")" Recetario/Recetario.toc || { echo "FALLO: $f no está en el .toc"; rc=1; }; done
grep -q "^## Version: 1.0.0" Recetario/Recetario.toc && echo "versión 1.0.0 OK" || { echo "FALLO: versión del .toc"; rc=1; }
# publicación: campos del .toc, licencia, empaquetado sin pruebas y sin código de depuración
for k in "Title: Recetario" "Notes:" "Notes-esES:" "Author: civanmoreno" "Interface: 16001" "X-Website: https://github.com/civanmoreno/recetario" "X-License: MIT"; do
  grep -q "^## $k" Recetario/Recetario.toc || { echo "FALLO: falta '## $k' en el .toc"; rc=1; }
done
for f in LICENSE README.md CHANGELOG.md .pkgmeta; do [ -f "$f" ] || { echo "FALLO: falta $f"; rc=1; }; done
grep -qx "package-as: Recetario" .pkgmeta && grep -q "tests" .pkgmeta && echo ".pkgmeta OK" || { echo "FALLO: .pkgmeta"; rc=1; }
grep -qE "Log\.lua|ns\.Log|RecetarioDB\.diag|\"diag\"" Recetario/*.lua Recetario/Recetario.toc && { echo "FALLO: queda código de registro/diagnóstico"; rc=1; } || echo "sin código de depuración OK"
grep -q "tests" tests/deploy.sh && grep -q 'cp -v Recetario/\*' tests/deploy.sh && echo "deploy solo copia Recetario/ OK"
# (v0.12.2) icono de artesanía (martillo y yunque) en el botón, el menú de addons y el .toc
grep -q 'ICON = "Interface\\\\Icons\\\\Trade_BlackSmithing"' Recetario/Minimap.lua && grep -q "^## IconTexture: Interface.Icons.Trade_BlackSmithing" Recetario/Recetario.toc && echo "icono Trade_BlackSmithing OK" || { echo "FALLO: icono del minimapa"; rc=1; }
python3 -I tests/extract.py /tmp/t.lua "$PWD/Recetario" && "$B/lua5.1" /tmp/t.lua 2>&1 | tail -15
[ "${PIPESTATUS[0]}" -eq 0 ] || rc=1
"$B/lua5.1" tests/security.lua "$PWD/Recetario" 2>&1 | tail -40
[ "${PIPESTATUS[0]}" -eq 0 ] || { echo "FALLO pruebas de seguridad"; rc=1; }
exit $rc
