# Changelog

## 2.0.0
- Profession links now open looking like the game's own profession window; the addon's own design is gone.
  - Player of your realm: the game's original window opens and the addon does nothing.
  - Player of another realm: a copy of that window (same size, art, recipe list on the left, detail with reagents on the right, skill bar, search box and Filter button) with the recipes their addon sends. It has no Create button.
- Saved recipes of another player show at once, with their date in a small line at the bottom, and are refreshed when the player answers. The search text, the folded categories and the selected recipe are kept.
- Reagents show how many you carry ("2/5"), as in the game.
- Your own recipes are seen in the game's window (K). Open each profession once so that the addon can share it. The addon's window for your recipes, its profession tabs and the one-click loading were removed.
- `/cf` and the minimap button (either click) open the crafter search, which has the same look.
- New: crafter list. In the search, tick the professions you offer and press "List me": others see you there with them, your level and number of recipes, until you press "Unlist me". `/cf work` does the same. Opening `/cf` shows who is available, by profession, with Whisper and View recipes. The search window is wider than the recipe one and has two tabs: Crafters and Messages. Nobody is listed without asking for it, and the chat is not read for it.
- New: Whisper opens the conversation inside the same window, with a list of conversations and unread messages. Whoever receives the message answers in the window too: a notice opens the conversation. Messages are shown as bubbles, with the crafter's professions on top. They are whispers that start with [CrossRealm], so the addon tells them from direct whispers: direct whispers always stay in the game's chat, even with the same player and while you are in the list. Messages of the window are not repeated in the game's chat, nor in a new whisper tab: with the window closed there is a notice on the screen, a sound and a number on the minimap button. A message that could not be delivered stays there, with the reason and a Retry button, and you are told when that crafter is available again. Crafters who log out leave the list at once, or in about a minute and a half if they are disconnected. Conversations are saved on your computer for a week, per character.
- Fix: opening a profession link no longer marks one of your own profession tabs in the game's window.
- Fix: Whisper in the crafter search failed with names that have a surname.
- The addon no longer uses protected buttons, nor hides or closes the game's profession window.

## 1.3.0
- The window now looks like the game's own interface: it is built from Blizzard's templates and textures (portrait frame with the addon's icon, title bar and close button; the game's search box; quest-log highlights; +/- category headers as in the profession window; the blue status bar for skills). Every template is optional: if a client lacks one, a simple look-alike is used.
- New layout (900x640): side bar on the left with the player (name, level and class), your professions drawn like the game's skill bars (icon, and a framed bar with the name and "150 / 300", filled with the skill; gold frame on the selected one) and Whisper / Find crafters; main column with the search box, the difficulty filters (in the game's difficulty colors) and the recipe list, and the detail panel on its right.
- Recipe list: icon framed in the item's quality color, the name in that color and a second line in the difficulty color; the selected recipe is highlighted in its difficulty color.
- Detail panel (click a recipe): icon, name, category and difficulty, and "Reagents:" one per line, with the quantity in the corner of the icon as in the game.
- Side bar summary under your professions: number of recipes per difficulty; click one to filter the list.
- The detail panel also shows what the recipe makes ("Creates:", the item's text) or its effect, below the reagents.
- Shift+click on a recipe, the result icon or a reagent puts its link in the chat, as everywhere in the game.
- Crafter search in the same window (the title changes): profession filter with counters in the side bar, results grouped by recipe under gold headings, an online icon per crafter and the Whisper / View recipes buttons.
- The game's own font with its shadow, a bit bigger than default.
- Art of the game's profession window: its category headings (ProfessionsRecipeListCategoryTemplate, with its collapse arrow); its background and header strip behind the window, the game's slot frame around icons and red panel buttons as there; borderless content areas (a soft dark tint over the art); soft highlights and faint gold rules; plain text links (Whisper, View recipes) in the crafter list. Clients without that art keep the plain game frame.
- Fix: with a difficulty filter or a search on, categories could not be folded. They now fold as usual (everything starts open again when the text or the filter changes), and the normal view keeps its own folds.
- Fix: clicking the active difficulty filter again did not turn it off.
- Fix: the recipe search (and opening the window from the minimap) failed on clients without the old GetItemInfo function; item names now come from C_Item.
- Fix: after closing the window, its invisible profession click areas stayed on the screen; a click where a profession had been loaded it and opened the window again. They are now removed when the window closes.
- Fix: one-click loading of a profession could not attach its click area to the profession buttons ("Cannot anchor protected frames to regions"); the click area is now placed at the button's screen position.
- Fix: characters have a first name and a surname, and a player's reply was discarded if the game gave the sender without the surname (or in another form). The sender is now recognised in every form; the recipes are still checked by the player's GUID.
- The debug log (`/cf debug`) also records the addon's requests and replies.
- Unchanged: loading, the combat fix and the addon icon. The "Collapse all" button was removed (each category still folds with its +/- button).

## 1.2.0
- New look: modern minimalist style (the one chosen from the mock-up). Solid near-black window with a single hairline border, cyan accent instead of gold, cool grey text, clean sans-serif font (Arial Narrow; Korean, Chinese and Russian clients keep the game's own font), no corner ornaments or gradients.
- Profession tabs are flat pills: the active one has a faint white fill and a short cyan underline, the others are muted, unloaded ones dimmer.
- Search box and difficulty/profession filters: flat fields with a hairline outline, cyan when focused or selected.
- Recipe list: flat rows with hover and selection washes (no side bar, no zebra stripes), small muted category headings with the count on the right, quality-colored icon frames and names, difficulty dot on the right.
- Detail panel and reagents on a faint lighter panel; the skill bar is a cyan-to-violet gradient.
- Own dark tooltip for recipes and reagents (title in quality color, difficulty, item lines, number of reagents). It is a plain, non-protected frame, so it also works in combat; if the game gives no item lines the normal game tooltip is used.
- Crafter search: results grouped by recipe on flat rows; "Whisper" is the cyan button and "View recipes" the grey one.
- Unchanged: the combat fix of 1.1.1 (nothing protected is a child of the window; it opens and closes in combat), loading, and communication between players. The addon icon is the same.

## 1.1.1
- Fix: the window could get stuck open during combat (X, Escape and the command did nothing). Cause: the profession tabs and the "Load profession" button were secure (protected) buttons parented to the window, which made the whole window protected in combat. They are now plain buttons; the secure click-to-load part is an invisible overlay outside the window that is only created and updated out of combat (postponed to the end of combat otherwise). Opening and closing no longer depend on any protected frame.
- Look: soft shadow around the window, subtle alternating rows in the recipe list, hover highlight on the profession tabs and the load button.

## 1.1.0
- Visual polish of the main window and the crafter search; nothing about loading or the communication between players was touched.
- Recipe list: each row shows the item's icon, its name in the item's quality color, a small dot with the difficulty and a subtitle ("Optimal · 3 reagents"). Hovering a recipe shows the game's own item tooltip. Names take their color as soon as the game has the item data.
- Profession tabs: each tab has the profession's icon and the active one is highlighted and underlined in gold; professions that are not loaded yet are shown dimmed.
- Crafter search: results are grouped by recipe, with a gold heading ("Cloak of Agility · 2 crafters") and, under it, each crafter with an online marker, level, number of recipes and home realm, plus the Whisper and View recipes buttons.
- The search starts by itself half a second after you stop typing (Enter and the Search button still work); it waits for the search cooldown instead of failing.
- Friendlier empty states: nothing typed yet, looking for crafters, nobody replied, no recipes match, nowhere to ask, profession not loaded.
- Gold titles and grey secondary text throughout; the crafter search title is gold.
- The window remembers where you left it after dragging it. (Resizing was left out on purpose: the layout is fixed.)

## 1.0.13
- New original icon: a round badge with a gold anvil inside a ring that is teal on one side and violet on the other (two realms joined by a bridge). It replaces the game's blacksmithing icon on the minimap button, in the big corner icon of the main window and of the crafter search, and in the addon list (`## IconTexture`). The icon is a 64x64 32-bit TGA with transparency in `Media/icon.tga`.

## 1.0.12
- The big icon in the corner of the main window is now always the addon's own icon (the same as the minimap button), for every profession and also while a profession is not loaded yet. The profession's own icon in the header was removed; the profession is identified by its name in the tabs and next to the skill bar. The "not loaded yet" message also uses the addon icon.

## 1.0.11
- The addon now shows its own icon (the same one as the minimap button and the addon list) in the top-left corner of the main window and of the crafter search window. The .toc IconTexture already used that icon.

## 1.0.10
- Fix: the minimap button (left click: crafter search, right click: main window) did nothing after 1.0.9. The one-click profession loading is kept; the secure parts it added to the window (profession tabs and the "not loaded" notice) are now built and updated with protected calls, so if the game refuses any of them the window and the crafter search still open, and the rest of the addon is untouched.
- Clicks on the minimap button no longer fail silently: an error is written to the debug log (`/cf debug`), shown as one chat line and passed to the game's error handler, and the next click tries again. Both clicks are logged ("MINIMAP left click → ok").
- New tests cover left and right click of the minimap button (also in combat and with failing secure parts), `/cf`, `/cf search` and the addon menu.

## 1.0.9
- New: your professions load with one click, no need to open each one with the K key. Clicking the tab of a profession that is not loaded yet (or the new "Load <profession>" button) casts that profession's spell through a secure button, exactly like the spellbook button, so the game allows it and nothing is blocked. The game's window stays invisible, the recipes are read, the window is closed and your recipes appear in the tab. One click loads one profession (the game allows one cast per click).
- Safe by design: the profession is identified by the game itself, so a list is never saved under another profession; nothing is touched in combat or if you already had a profession window open. If the game does not open it, you get a friendly message with "Try again".
- Redesigned the "profession not loaded yet" message: short, friendly and centered in the window instead of an error-like block of text.

## 1.0.8
- Fix: removed the automatic background loading of your professions. The game blocks addons from opening a profession by themselves (ADDON_ACTION_BLOCKED, error notices on login), and the read then picked up another open profession's list (Enchanting saved as First Aid). The addon no longer calls OpenTradeSkill at all.
- Professions are saved when you open them yourself (K key or spellbook); a list the client cannot attribute to a profession is never saved under another one.
- The "not loaded yet" message now says what to do: open that profession once yourself, wait a couple of seconds and close it.

## 1.0.7
- Renamed to CrossRealm Crafters: addon folder and .toc are now `CrossRealmCrafters`, saved variables `CrossRealmCraftersDB`, command `/crossrealmcrafters` (`/cf` still works). Existing saved data from test versions is not migrated.
- English by default: all texts, code comments, tests and documentation are in English. Spanish (esES / esMX) is kept as a localization.
- Commands: the English forms are documented (`/cf search`, `view`, `minimap`, `realm`, `channel`); the Spanish words (`buscar`, `ver`, `minimapa`, `reino`, `canal`) remain as aliases. The old `/rec` alias was removed.
- Repository cleanup before publishing: mockups, personal scripts and internal notes were removed from the repository.
- Renamed for release: the addon is now called "CrossRealm Crafters". Only the visible name changed (.toc title, window and chat texts, README). The folder, saved variables (`CrossRealmCraftersDB`), addon-message prefix and hidden channel are unchanged, so saved data and compatibility with 1.0.x players are kept.

## 1.0.6
- Release: a GitHub Actions workflow builds the addon zip and publishes a GitHub Release when a v* tag is pushed. Install instructions added to the README. Project links point to https://github.com/civanmoreno/crossrealm-crafters.

## 1.0.5
- New: your own professions load automatically. Clicking a profession tab with no saved data (or outdated data) opens that profession silently with C_TradeSkillUI.OpenTradeSkill, reads the recipes, closes it and fills the tab by itself (it shows loading… meanwhile). Missing professions are also loaded in the background shortly after login. The native window stays invisible (alpha 0) during the read, nothing is touched in combat or if you already have a profession open, one profession at a time with a short pause. If the game refuses, the tab says so clearly and keeps the old notice. Every attempt is written to the debug log.

## 1.0.4
- Fix: secondary professions (Cooking, First Aid) were never saved because the client's profession API returns an empty skill line and name for them; they are now identified from their first recipe, the legacy API or the window title.
- New: a diagnostic log (`CrossRealmCraftersDB.debuglog`, max 200 lines, on by default) records every own-profession opening: events, skill line, name, recipe count and whether it was saved or why not. `/cf debug` toggles it, `/cf debug borrar` clears it.

## 1.0.3
- Fix: a profession whose recipe list loads late (e.g. Cooking) is retried instead of being skipped.
- New: `/cf debug` writes a small diagnostic log (what the profession API returns) to the saved variables.

## 1.0.2
- Fix: secondary professions (Cooking, First Aid) were missing or empty in your own recipes window. Tabs no longer skip professions by position (it varies by client), the parent profession name is used, and recipes are saved even if the game omits the learned flag.

## 1.0.1
- Renamed the addon (folder, .toc, texts, globals, addon-message prefix and hidden channel).
- Commands: `/cf` and `/crossrealmcrafters` (`/rec` kept as an alias).

## 1.0.0
First public release.
- Clicking a profession link in chat opens the addon's own window with that player's recipes (no need to open the native profession window).
- Your own recipes are saved automatically for every profession, with a tab per profession.
- Crafter search: find players who can craft something, with profession filter and "view recipes".
- Minimap button (left click: crafter search, right click: your recipes, drag to move, `/cf minimapa` to hide).
- Cache of other players' recipes, shown with a notice and date when the owner is offline.
- Players from other home realms: reached through hidden addon messages (the other player needs the addon).
- Safety limits on incoming messages, searches, replies and saved data.
- Removed all debug/diagnostic code (`/cf log`, `/cf diag`, detailed logs).

## 0.12.x
- 0.12.3: tabs for all your professions, safer saving, search limits raised to 6.
- 0.12.2: new minimap/addon-menu icon (hammer and anvil).
- 0.12.1: minimap button.
- 0.12.0: graphical crafter-search panel.

## 0.11.x
- Live crafter search (hidden channel, guild and group), limits and tests; fallback to the native window.

## 0.10.x
- Loading indicator, window never reopens after closing it, hidden channel and guild/group routes.

## 0.5 – 0.9
- Own window with item tooltips and recipe details, API-based reading of linked professions, realm detection, cache.

## 0.1 – 0.4
- First versions: saving recipes, addon-message protocol and the dark minimalist window.
