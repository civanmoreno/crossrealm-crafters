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

The text below is the same as `curseforge/DESCRIPTION.md` (keep both in sync).

# CrossRealm Crafters

**See the professions and recipes of players from other realms, and find who can craft what you need.**

In WoW Forever, clicking a profession link from a player on another realm shows nothing. CrossRealm Crafters fixes that: it opens their full recipe list in a window that looks like the game's own. Install it and click links as usual; there is nothing to configure.

## Features
- **Cross-realm recipe viewer**: click a profession link in chat and see all of that player's recipes, with reagents, tooltips and search, laid out like the default profession window. Players of your own realm open in the game's original window.
- **Crafter list**: tick the professions you offer, press "List me" and others see you with them; open `/cf` to see who is available, view their recipes or write to them. Only who asks for it is listed.
- **Messages in the same window**: talk to a crafter without leaving it, with unread messages, a notice on the screen and a number on the minimap button. If a message cannot be delivered, it stays there with a Retry button.
- **Crafter search**: type an item or profession and see which online players with the addon can make it. The list and the search reach your realm, your guild and your group; players of other realms may not always appear, because WoW Forever does not reliably carry chat channels across realms.
- **Automatic**: your professions are saved when you open them (K) so that others can see them, and other players' recipes are cached for when they are offline.
- **Minimap button**: click to search crafters.

## Commands
- `/cf` opens the crafter search
- `/cf search <text>` finds crafters
- `/cf work` enters or leaves the crafter list
- `/cf view <Name>` requests a player's recipes

## Important
Cross-realm data travels through hidden addon messages, so **both players need CrossRealm Crafters installed**. Tell your friends and guild!

Messages written from the addon's window are ordinary whispers that start with `[CrossRealm]`; whoever does not have the addon reads them in their chat with that mark. Your direct whispers are never touched. Conversations are saved only on your computer, for a week.

Made for **WoW Forever** (Interface 16001). No external libraries.

---

## Other fields
- **Project ID line for the .toc** (after CurseForge gives you the number): `## X-Curse-Project-ID: <number>`
- **Release type**: Beta until tested in game, then Release.
- **Changelog**: `CHANGELOG.md`, section of the version uploaded.
- **Upload file**: zip with the `CrossRealmCrafters` folder at its root (the GitHub Release workflow builds `CrossRealmCrafters-<version>.zip`).
