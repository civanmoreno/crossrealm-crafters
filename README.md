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
| `/cf search <text>` | search for crafters |
| `/cf view <Name>` | request a player's recipes |
| `/cf minimap` | show/hide the minimap button |
| `/cf realm [Name]` | show a player's home realm |
| `/cf channel` | show the hidden channel number |
| `/cf chat` | toggle verbose progress messages in chat |
| `/cf debug` / `/cf debug clear` | toggle / clear the diagnostic log |

`/crafterfinder` works as a long form of `/cf`. The Spanish words `buscar`, `ver`, `minimapa`, `reino` and `canal` are accepted as aliases of `search`, `view`, `minimap`, `realm` and `channel`.

Data saved under the addon's earlier names (`RecetarioDB`) is migrated automatically.

## Languages
Texts are in English by default. Spanish clients (esES / esMX) get a full Spanish localization automatically.

## Limitations
- **Players from other home realms**: the server does not hand over their linked professions, so it only works if **the other player also has CrossRealm Crafters installed** (requests travel as hidden addon messages). Both players should use the same version.
- Recipes can only be read from a player once they have opened/saved their profession with the addon.

## Install
1. Download `CrafterFinder-<version>.zip` from the [latest Release](https://github.com/civanmoreno/crossrealm-crafters/releases/latest).
2. Unzip it into `World of Warcraft/_forever_/Interface/AddOns` (you should end up with `AddOns/CrafterFinder/CrafterFinder.toc`).
3. Restart the game or type `/reload`.

Manual alternative: copy the `CrafterFinder` folder from this repository to the same place.

Source: https://github.com/civanmoreno/crossrealm-crafters

## Development
Tests live in `tests/` and are not part of the published package. `bash tests/check.sh` runs the syntax check (`luac5.1`) and the simulated-WoW-API tests (`lua5.1`).

License: MIT.
