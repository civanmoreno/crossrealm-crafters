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

In WoW Forever, clicking a profession link from a player on another realm shows nothing. CrossRealm Crafters fixes that: it opens the full recipe list of any player, even cross-realm, in its own window.

## Features
- **Cross-realm recipe viewer**: click a profession link in chat and see all of that player's recipes, with reagents, tooltips and search.
- **Crafter search**: type an item or profession and see which online players can make it.
- **Automatic**: your professions are saved on their own, and other players' recipes are cached for when they are offline.
- **Minimap button**: left click to search crafters, right click to open your recipes.

## Commands
- `/cf` opens your recipes
- `/cf search <text>` finds crafters
- `/cf view <Name>` requests a player's recipes

## Important
Cross-realm data travels through hidden addon messages, so **both players need CrossRealm Crafters installed**. Tell your friends and guild!

Made for **WoW Forever** (Interface 16001). No external libraries.

---

## Other fields
- **Project ID line for the .toc** (after CurseForge gives you the number): `## X-Curse-Project-ID: <number>`
- **Release type for the first upload**: Beta (change to Release once tested in game).
- **Changelog for the first file**: see `CHANGELOG.md`, section 1.0.7.
- **Upload file**: zip with the `CrossRealmCrafters` folder at its root (the GitHub Release workflow builds `CrossRealmCrafters-<version>.zip`).
