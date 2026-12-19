# CrossRealm Crafters

*(Formerly "Crafter Finder". The folder and saved data keep the old internal name `CrafterFinder`.)*

World of Warcraft addon (WoW Forever / Interface 16001) that shows other players' profession recipes in its own clean window when you click their profession link in chat, lets you search for crafters, and keeps your own recipes ready to share.

## What it does
- **Profession links**: click a profession link in chat and CrossRealm Crafters opens its own window with the recipes (icons, difficulty colors, reagents, item tooltips, skill bar, search box). It works even when the normal link shows nothing.
- **Your recipes**: saved automatically when you log in and when you open each profession. One tab per profession.
- **Crafter search**: find players who can craft an item (hidden channel, guild and group), filter by profession and open their recipe list.
- **Cache**: recipes of other players are remembered; if the owner is offline you see the saved data with a notice and its date.
- **Minimap button**: left click opens the crafter search, right click opens your recipes, drag to move it.

## Usage
Nothing to configure: link your profession as usual and click links in chat. Shift/Ctrl/Alt clicks and right clicks keep the normal game behaviour.

## Commands
| Command | Action |
|---|---|
| `/cf` | open your recipes |
| `/cf buscar <text>` (`/cf search`) | search for crafters |
| `/cf ver <Name>` (`/cf view`) | request a player's recipes |
| `/cf minimapa` (`/cf minimap`) | show/hide the minimap button |
| `/cf reino [Name]` (`/cf realm`) | show a player's home realm |
| `/cf canal` | show the hidden channel number |
| `/cf chat` | toggle verbose progress messages in chat |

`/crafterfinder` also works, and `/rec` is kept as an alias. Data saved by the old "Recetario" name (`RecetarioDB`) is migrated automatically.

## Limitations
- **Players from other home realms**: the server does not hand over their linked professions, so it only works if **the other player also has CrossRealm Crafters installed** (requests travel as hidden addon messages). Both players should use the same version.
- Recipes can only be read from a player once they have opened/saved their profession with the addon.

## Install
1. Download `CrafterFinder-<version>.zip` from the [latest Release](https://github.com/civanmoreno/crafterfinder/releases/latest).
2. Unzip it into `World of Warcraft/_forever_/Interface/AddOns` (you should end up with `AddOns/CrafterFinder/CrafterFinder.toc`).
3. Restart the game or type `/reload`.

Manual alternative: copy the `CrafterFinder` folder from this repository to the same place.

Source: https://github.com/civanmoreno/crafterfinder

Tests (kept in the repository, not in the published package): `bash tests/check.sh`.

License: MIT.

---

## Resumen en español
CrossRealm Crafters es un addon que abre su propia ventana con las recetas de cualquier jugador al hacer clic en su enlace de profesión del chat (aunque el enlace normal no muestre nada), guarda tus recetas automáticamente (una pestaña por profesión), busca artesanos y recuerda en caché las recetas de otros.

- **Uso**: no hay nada que configurar; enlaza tu profesión y haz clic en enlaces como siempre.
- **Comandos**: `/cf` (tus recetas), `/cf buscar texto`, `/cf ver Nombre`, `/cf minimapa` (mostrar/ocultar el botón), `/cf reino [Nombre]`, `/cf canal`, `/cf chat`.
- **Botón del minimapa**: clic izquierdo = buscar artesanos; clic derecho = tus recetas; arrástralo para moverlo.
- **Limitación**: con jugadores de **otro reino de origen** el servidor no entrega sus profesiones, así que solo funciona si **el otro jugador también tiene el addon** instalado.
