#!/bin/bash
# Compara (md5) y copia Recetario/ al cliente del juego. Uso: bash tests/deploy.sh [--copy]
cd "$(dirname "$0")/.." || exit 1
D="/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/Recetario"
if [ "$1" = "--copy" ]; then mkdir -p "$D" && cp -v Recetario/* "$D"/; fi
ls -la "$D"
for f in Recetario/*; do
  b=$(basename "$f")
  a=$(md5sum < "$f" | cut -d' ' -f1)
  c=$(md5sum < "$D/$b" 2>/dev/null | cut -d' ' -f1)
  if [ "$a" = "$c" ]; then echo "IGUAL  $b"; else echo "DISTINTO $b"; fi
done
