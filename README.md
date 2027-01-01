# CrossRealm Crafters

World of Warcraft addon (WoW Forever / Interface 16001) that makes the profession links of players from other realms work: they open in a window like the game's own. It also lets you search for crafters and keeps your recipes ready to share.

## What it does
- **Profession links**: click one in chat as usual. If the player is from your realm, the game's original window opens. If they are from another realm, where the game shows nothing, CrossRealm Crafters opens a copy of that window with their recipes (without the Create button).
- **Your recipes**: saved automatically when you open each profession with the game's window (K), so that others can see them. Open each one once.
- **Crafter list**: open `/cf` to see who is available, or tick there the professions you offer and press "List me" to appear in it. Only who asks for it is listed.
- **Messages**: "Whisper" opens a conversation inside the same window. Those messages are ordinary whispers that start with `[CrossRealm]`, so direct whispers are told apart and stay in the game's chat. Undelivered messages can be retried. Conversations are saved on your computer for a week.
- **Crafter search**: find players who can craft an item (hidden channel, guild and group), filter by profession and open their recipe list.
- **Saved recipes**: recipes of other players are remembered; if the owner is offline you see the saved data with its date.
- **Minimap button**: click to open the crafter search, drag to move it.

## Usage
Nothing to configure: link your profession as usual and click links in chat. Shift/Ctrl/Alt clicks and right clicks keep the normal game behaviour.

## Commands
| Command | Action |
|---|---|
| `/cf` | open the crafter search |
| `/cf search <text>` | search for crafters |
| `/cf work` | enter / leave the crafter list |
| `/cf view <Name>` | request a player's recipes |
| `/cf minimap` | show/hide the minimap button |
| `/cf realm [Name]` | show a player's home realm |
| `/cf channel` | show the hidden channel number |
| `/cf chat` | toggle verbose progress messages in chat |
| `/cf debug` / `/cf debug clear` | toggle / clear the diagnostic log |

`/crossrealmcrafters` works as a long form of `/cf`. The Spanish words `buscar`, `ver`, `minimapa`, `reino` and `canal` are accepted as aliases of `search`, `view`, `minimap`, `realm` and `channel`.

Data saved by earlier test versions is not kept.

## Languages
Texts are in English by default. Spanish clients (esES / esMX) get a full Spanish localization automatically.

## Limitations
- **Players from other home realms**: the server does not hand over their linked professions, so it only works if **the other player also has CrossRealm Crafters installed** (requests travel as hidden addon messages). Both players should use the same version.
- **The list and the search reach players of your realm, your guild and your group**: in WoW Forever custom chat channels do not reliably cross the hidden realms, so players of other realms may not always appear.
- Recipes can only be read from a player once they have opened/saved their profession with the addon.

## Install
1. Download `CrossRealmCrafters-<version>.zip` from the [latest Release](https://github.com/civanmoreno/crossrealm-crafters/releases/latest).
2. Unzip it into `World of Warcraft/_forever_/Interface/AddOns` (you should end up with `AddOns/CrossRealmCrafters/CrossRealmCrafters.toc`).
3. Restart the game or type `/reload`.

Manual alternative: copy the `CrossRealmCrafters` folder from this repository to the same place.

Source: https://github.com/civanmoreno/crossrealm-crafters

## Development
Tests live in `tests/` and are not part of the published package. `bash tests/check.sh` runs the syntax check (`luac5.1`) and the simulated-WoW-API tests (`lua5.1`).

License: MIT.
