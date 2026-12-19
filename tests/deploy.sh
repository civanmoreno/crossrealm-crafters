#!/bin/bash
# Compara (md5) y copia la carpeta CrossRealmCrafters/ (incluida Media/) al cliente del juego (los tests no se copian).
# Uso: bash tests/deploy.sh [--copy]
cd "$(dirname "$0")/.." || exit 1
D="/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/CrossRealmCrafters"
if [ "$1" = "--copy" ]; then
  mkdir -p "$D" && cp -rv CrossRealmCrafters/. "$D"/
  # quita del juego los archivos que ya no existen en el addon
  (cd "$D" && find . -type f) | while read -r f; do [ -e "CrossRealmCrafters/$f" ] || { echo "borrando $f"; rm -f "$D/$f"; }; done
fi
ls -laR "$D"
(cd CrossRealmCrafters && find . -type f) | while read -r f; do
  a=$(md5sum < "CrossRealmCrafters/$f" | cut -d' ' -f1)
  c=$(md5sum < "$D/$f" 2>/dev/null | cut -d' ' -f1)
  if [ "$a" = "$c" ]; then echo "IGUAL  $f"; else echo "DISTINTO $f"; fi
done
