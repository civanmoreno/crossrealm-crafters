# CurseForge project sheet: CrossRealm Crafters

Everything below is ready to copy and paste into the CurseForge project page.

---

## Project name
CrossRealm Crafters

## Logo
`curseforge/logo.png` (512x512 PNG, source in `curseforge/logo.svg`)

## Summary (max 100 characters)
View other players' professions and recipes across realms, and find crafters. Needs the addon.

(94 characters)

## Main category
Professions

## Additional categories
- Chat & Communication
- Miscellaneous (optional, only if CurseForge asks for a third one)

## Game / version
- Game: World of Warcraft (WoW Forever, retail 1.60.1.x client, `_forever_` folder)
- Game version: Interface 16001 (shown by CurseForge as the 1.60.1 / WoW Forever line; pick the closest entry in the version list)

## License
MIT (the repository `LICENSE` file is MIT). In CurseForge choose "MIT License".

## Links
- Source code: https://github.com/civanmoreno/crossrealm-crafters
- Issues: https://github.com/civanmoreno/crossrealm-crafters/issues
- Wiki / Website: https://github.com/civanmoreno/crossrealm-crafters

(The GitHub repository must be public for these links to work.)

---

## Description (Markdown, paste as is)

# CrossRealm Crafters

**See the professions and recipes of players from other realms, and find who can craft what you need.**

## The problem
In WoW Forever, clicking a profession link from a player on another (home) realm shows nothing: the game does not hand over their recipes across realms. Finding a crafter usually means shouting in chat and hoping.

## The solution
CrossRealm Crafters opens its own clean window with the recipes of any player, **including players from other realms (cross-realm)**, something the normal in-game link does not allow. It also includes a **crafter finder**: type an item or a profession and see which online players can make it.

## Features
- **Cross-realm profession viewer**: click a profession link in chat and read the full recipe list of that player, even from another realm. Icons, difficulty colors, reagents, item tooltips, skill bar and a search box.
- **Crafter finder**: search by item or profession and get the list of online crafters (through a hidden addon channel, guild and group). Filter by profession and open their recipes with one click.
- **Your recipes, always ready**: your professions are saved automatically (one tab per profession, secondary professions included), so others can see them at any time.
- **Cache**: recipes of other players are remembered. If the owner is offline you still see the saved data, with a clear notice and the date.
- **Minimap button**: left click opens the crafter search, right click opens your recipes, drag to move it.
- Minimal dark interface with soft gold accents. English and Spanish texts.

## How to use
1. Install the addon (see below) and log in. Nothing to configure.
2. Open your professions once or just wait: they are saved automatically.
3. Click any profession link in chat. The CrossRealm Crafters window opens with that player's recipes.
4. To find a crafter, left click the minimap button (or type `/cf search <text>`) and enter an item or profession.

Shift, Ctrl, Alt and right clicks keep the normal game behaviour.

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

`/crafterfinder` also works. The Spanish words `buscar`, `ver`, `minimapa`, `reino` and `canal` are accepted as aliases.

## Important: both players need the addon
For players from **another home realm**, the server does not deliver their professions, so the data travels as hidden addon messages between players. **It only works with players who also have CrossRealm Crafters installed** (ideally the same version). Players from your own realm work with the normal link even without the addon. The crafter search only gets answers from online players running the addon. Tell your friends and guildmates to install it!

## Compatibility
- **WoW Forever** (retail 1.60.1.x client, `_forever_` folder), **Interface 16001**.
- No external libraries. Safe with the Midnight addon restrictions (secret values are checked).

## Install
1. Download the latest file from the Files tab.
2. Unzip into `World of Warcraft/_forever_/Interface/AddOns` (you should get `AddOns/CrafterFinder/CrafterFinder.toc`).
3. Restart the game or type `/reload`.

The internal folder and saved-data name is still `CrafterFinder` (the addon was previously called "Crafter Finder"), so existing data and compatibility with older versions are kept.

## Links
- Source code: https://github.com/civanmoreno/crossrealm-crafters
- Report bugs and ideas: https://github.com/civanmoreno/crossrealm-crafters/issues

License: MIT.

---

## Other fields
- **Project ID line for the .toc** (after CurseForge gives you the number): `## X-Curse-Project-ID: <number>`
- **Release type for the first upload**: Beta (change to Release once tested in game).
- **Changelog for the first file**: see `CHANGELOG.md`, section 1.0.7.
- **Upload file**: zip with the `CrafterFinder` folder at its root (the GitHub Release workflow builds `CrafterFinder-<version>.zip`).
