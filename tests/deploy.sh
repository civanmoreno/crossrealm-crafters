#!/bin/bash
# Compara (md5) y copia SOLO la carpeta Recetario/ al cliente del juego (los tests no se copian).
# Uso: bash tests/deploy.sh [--copy]
cd "$(dirname "$0")/.." || exit 1
D="/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/Recetario"
if [ "$1" = "--copy" ]; then
  mkdir -p "$D" && cp -v Recetario/* "$D"/
  # quita del juego los archivos que ya no existen en el addon (p. ej. Log.lua)
  for f in "$D"/*; do [ -e "Recetario/$(basename "$f")" ] || { echo "borrando $f"; rm -f "$f"; }; done
fi
ls -la "$D"
for f in Recetario/*; do
  b=$(basename "$f")
  a=$(md5sum < "$f" | cut -d' ' -f1)
  c=$(md5sum < "$D/$b" 2>/dev/null | cut -d' ' -f1)
  if [ "$a" = "$c" ]; then echo "IGUAL  $b"; else echo "DISTINTO $b"; fi
done
