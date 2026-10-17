# Project Zomboid Save Manager

A standalone Build 42 single-player save browser, mod ID `PZSaveManager`.

Enable **Save Manager** in the game's Mods screen, then select **Load** on the main menu. Load opens our Save Manager browser. This folder is already in the local Zomboid mods directory. Restart the game after enabling the mod if the menu has not refreshed.

Load is the default highlighted main-menu entry when a controller connects. Press A to open Save Manager. There is no duplicate menu entry. The menu stays open at startup, and the in-game pause menu keeps its native default. Load remains available when the save list is empty.

## First version

- Flat save list; search names, modes, and survivors.
- Character name and a dimmer game mode on one line, with a smaller, dimmer uppercase last-played date below. Saves without named characters use their save name.
- Recent game-provided ordering, character-name sorting, and mode sorting.
- Selected-save preview, date, survivor status, character counts, and difficulty when provided by the game. Actual save/map/mod problems appear beneath the thumbnail; routine check messages and format numbers are hidden.
- The right pane focuses on the save and survivor. Mod browsing and editing live in Manage Mods; there is no separate mod list in save details.
- Saves with a captured outfit can show a rotating full-body mannequin of the primary survivor, including modded saves. A per-save switch chooses the best-effort character or thumbnail. See Character previews below.
- Native map/version checks and native loading, including mod-set changes and character creation.
- **Manage Mods** opens our own smaller two-pane overlay: searchable mod list on the left, selected mod image and toggle on the right.
- Draft changes stay separate until Apply. Native dependency logic enables requirements and disables dependent mods, including when a missing requirement is removed. Missing saved IDs remain visible and can be removed explicitly.
- Toggling mods updates their status in place without removing or rearranging rows. The default **Save's mods** view retains disabled mods throughout the draft, including when searching, so installed mods can be enabled again. **All mods** includes installed mods outside the save's set.
- **Review changes** opens the **Pending changes** view and clears the old search so every pending enable/disable is visible, including dependency changes. Rows show mod names, IDs, and **Will enable**/**Will disable**. Undoing a change leaves its row in place as **Unchanged**; reopening Review shows only the remaining changes. Reviewing does not write to the save.
- Each mod preview has a **Steam Workshop** button. It uses the mod's actual Workshop ID and the game's native Steam overlay. The button is disabled for missing/local mods without a known Workshop page, or when the Steam overlay is unavailable.
- The overlay backdrop dims only the Save Manager window. The browser itself is centered and translucent, leaving the menu backdrop visible.
- **Delete save** is available directly in the bottom action row, using the game's confirmation dialog. It deletes the entire selected world and all its characters. Controller navigation can reach it from the save list; keyboard Delete opens confirmation.

The visual direction is controller first: spacious rows, 48-pixel action buttons, muted dark colors, clear selection borders, and native controller button textures. Action buttons use the game’s own icons where suitable and space permits; decorative icons disappear while controller focus/hints are active, preserving the native hint size and labels. Enabled mods use green dots; disabled mods use gray dots, with a text status below each name. Mouse and keyboard remain supported. Both screens explicitly position their controls and scrollbars so native resize anchors cannot displace them. Player controls share a consistent width, and clipping preserves complete UTF-8 characters.

## Controls

Controller: D-pad selects saves. A plays, B returns to the menu, and Y (top face button) manages this save's mods. Use the game's navigation modifier (native bumper navigation overlay) to move between save search, sort, the character mannequin when available, and the bottom action buttons. On the mannequin, left/right rotates, A plays, B returns focus to the save list, X switches the preview, and Y opens Manage Mods. The preview switch is also reachable through native navigation. Move down from the save list to Delete save, then A opens confirmation; B cancels the dialog. Search fields use the native on-screen keyboard. In the mod overlay: X toggles the selected mod, Y applies, B discards and returns. Use native navigation to reach search, the right pane, Workshop, Review changes, and the Save's mods/All/Problems/Pending changes filter. A activates the focused button.

Keyboard: Up/Down selects saves. Q/E turns the mannequin; P switches between character and thumbnail. Tab cycles save search and the save list. F focuses save search; S cycles sorting; M opens Manage Mods; Delete requests save deletion; Enter plays; Escape exits. While searching, Enter or Escape exits text input without loading. Mouse: click rows, use save search and sort, scroll the save list, double-click a save to play, or use action buttons. Both screens have a top-right close button; closing the mod overlay discards pending changes.

In the mod overlay, keyboard X/Space/Enter toggles, C reviews changes, W opens the selected mod's Workshop page, Y applies, Escape discards, F/Tab enters search, and S cycles the filter. Mouse users can select a row and click its toggle, double-click a row, search, select a filter, and use Review changes or Steam Workshop. Shortcuts are suppressed while typing in search.

Mod availability means the installed game's metadata resolver found the configured ID and reported it available. This is not a full compatibility check. Only the selected preview and expensive mod/map details are requested on demand. Save discovery reads metadata for list search and survivor summaries.

Text save details use the game's `getSaveInfo` metadata. Its character records contain ID, name, and alive/dead status; zombie kills and survival time are not exposed for unopened saves and are omitted. Missing details are hidden. Close buttons use the game's own close-icon texture, with an ASCII X fallback if the texture is unavailable.

## Character previews

The first RPG-style step is a native mannequin for the living primary survivor. It does not add a multi-character chooser or change which survivor the native Play action loads.

After a real single-player save, Save Manager captures the already loaded character’s native appearance and worn-clothing strings. It stores a small, bounded text snapshot under `~/Zomboid/Lua/SaveManager/Appearance/`, outside the world and player databases. The browser builds an isolated descriptor and displays it through the game’s `CharacterCreationAvatar`, reusing one component per browser. Rotation uses the native buttons/controller behavior, with Q/E keyboard shortcuts. No Java code, custom model renderer, saved-player loading, or database parsing is added.

The user-selected policy is now **best effort**, including with clothing and attachment mods enabled. Installed items with valid native appearance strings and ready clothing assets are reconstructed. Unknown, missing, unsupported, duplicate-location, failing or not-ready items are skipped individually. Held weapons and attached props are omitted. Modded items may be shown when their scripts and visuals are currently installed. Mod code that alters base character models can still affect the native renderer; this approach does not isolate or undo those changes.

The label **Best-effort outfit** is intentional. This is a historical capture, not an exact live view: native strings do not preserve every injury, scar, blood or dirt detail, and omitted clothing can leave bare areas. The **Use thumbnail / Use character** button (keyboard P, controller X) lets the player choose. The choice is remembered separately for each save on each device in a generated `.view.txt` file alongside the appearance cache. Only an explicit switch writes the preference. It survives snapshot invalidation and game restarts; corrupt/missing preferences default to character mode. Preference write errors are visible, while the current session can still switch views.

**Enable Save Manager for that save in Manage Mods**, then play and save once before an outfit can be captured. PZ loads each world’s saved mod set, so global enablement alone does not keep the capture callback loaded in an older world that omits this mod. The browser explains this when a capture is unavailable. No snapshot, incompatible build/date, ambiguous or deceased primary survivor, invalid body data, or failed component construction uses the thumbnail automatically. The snapshot must match the game build, folder and unique living primary name/SQL ID. Native dates have minute precision and are only an extra rejection check. Playing without this mod cannot invalidate an old capture. There is no exposed native render-completion signal, so a later engine rendering failure cannot be reliably detected in Lua; the manual thumbnail choice remains available when a snapshot exists.

Starting a single-player session invalidates its old appearance snapshot. Successful saves replace it; failed captures leave it unavailable. Confirmed whole-save deletion invalidates its snapshot. Preference files are separate and are not overwritten by capture or invalidation. Snapshots and preferences stay local and are not transferred when syncing mod code. The view switch is a compact, muted text control beneath the preview, with a border/background only on hover or focus.

Capture folder keys use PZ's `getFileSeparator()`, matching native save discovery and metadata lookup on macOS, Linux, Windows and Windows under Proton. They do not infer the game platform from the host operating system. Expected capture/identity/body rejection returns a thumbnail fallback without deliberately raising `error()` (which Kahlua logs even inside `pcall`). Native and Proton installations may use different PZ user directories; each keeps its own local cache and view preferences.

## Validation

Run every check from this folder:

```sh
for file in tests/*_spec.lua; do lua "$file" || exit; done
for file in 42/media/lua/client/SaveManager/*.lua tests/*.lua; do luac -p "$file" || exit; done
```

The eight test scripts cover model search/sorting and unreadable metadata/dates; controller routing; isolated drafts and current-mod restoration after write/preparation failures; removing missing requirements and their dependents; exact pending diffs including dependency changes and reversions; stable rows during review; Workshop ID routing and overlay availability; deletion bound to the confirmed folder and refreshed discovery; blocked navigation behind dialogs; constructing the browser without configuration controls; native Load routing and default controller focus; best-effort modded item reconstruction and individual omissions; per-save preview preference persistence and failure handling; bounded snapshot persistence, build/folder/date rejection, invalidation and reader/writer failures; native mannequin reuse and equipment/asset rejection; cached mod details and hidden-screen resize handling; and layout, scrollbar placement, muted status dots, and UTF-8 clipping. Layout checks simulate deferred anchor movement at 1024×768, 1280×800, and 1920×1080 with normal and larger text. These use simulated game data and never modify actual saves or open actual Steam pages.

Mac mouse/keyboard smoke testing on Build 42.21.0 verified native Load routing, search/no matches, sorting, stable mod toggles/reversion, review, discard, native apply to a disposable copied save, confirmed deletion of that copy, and removal of the old details Mods box. Returning from Manage Mods preserves the browser. The seven original save mod files were unchanged. Steam Workshop was disabled because the overlay was unavailable in that session. Some Mac computer-control captures briefly omitted individual text glyphs immediately after input; later captures redrew them correctly. The cause is not established and should be checked on the physical display. Native gameplay loading and post-save appearance capture were verified on a disposable vanilla world. A full game restart then showed the cached mannequin in the normal browser before entering any world; rotation, empty-search hiding and restoration worked. The removed details Mods box stayed absent. Physical Steam Deck/controller behavior for the new mannequin still needs device testing. At 1280×800, test:

1. Enable mod, restart, and verify Load is highlighted by default and opens Save Manager. Return to the menu with mouse, Escape, and B. Reopen Load and verify the browser is reused. The pause menu must keep its native default.
2. Navigate every control with a controller, including save search keyboard, sorting, the mannequin, Delete save, and Manage Mods. Check native A/B/X/Y hints and focus after returning from each action.
3. Search with punctuation and no matches; change selection and sorting with mouse and keyboard. Verify typing cannot trigger loading/deletion.
4. Press Y on a save: confirm the smaller overlay, manager-only backdrop, left mod list, right image/toggle, and native X/Y/B hints. Toggle with X, test dependency changes, discard once and verify the save is unchanged, then apply and confirm only that save changed. Verify the same save remains selected afterward. Disable an installed mod and enable it again: the row must remain selected in the same position. Test all four filters and search with each input method. Review with a restrictive search active: every pending change, including dependencies, must appear. Revert a change in Review and verify its row stays in place as Unchanged; reopen Review and verify it is omitted. Open a Workshop mod's page and verify Steam's overlay appears with the correct item. Local/missing mods and disabled overlays must not open a page. This edits the configured set; it does not download workshop updates.
5. Inspect absent thumbnails, missing mods/maps, old/new world formats, dead survivors, and multiple characters.
6. Load with an unchanged and a different mod set; verify native reset and character-creation paths. Keep the browser mod enabled in sets where it is wanted after reset.
7. Resize the window and change UI scale; inspect labels, buttons, previews, focus and scrolling. Repeat after returning to the main menu and reopening the browser. Both scrollbars must remain inside their lists, all bottom actions must share a row, and mod status dots must remain muted green/gray.
8. Verify Delete save is visible and reachable through controller navigation. On a disposable save, open confirmation and cancel with B once, then confirm deletion and confirm the browser still works afterward. Search and sort afterward: deleted entries must not return. With the dialog open, keyboard navigation must not change the save behind it. Deleting the last matching search result must preserve other saves; deleting the last actual save must leave an empty, usable browser. With the last save deleted, Load must remain available and open the empty browser.

The best-effort revision was also tested with the normal Mac mod set loaded. The captured vanilla survivor rendered, its thumbnail choice survived a complete process restart, and P restored the mannequin. Save Manager was then enabled through Manage Mods for the Mac Garrett test world; after loading and saving, its capture contained 12 worn items and 44 active mods, including ZomBoy and bundled mod clothing. Garrett's firefighter outfit and wearable gear rendered in the browser, and both the button and P switched between his mannequin and thumbnail. A further restart confirmed Garrett's cached preview before entering a world, the smaller muted switch, and a viewport filling its container with the inherited duplicate frame removed. This intentionally added Save Manager to that Mac world's mod list; the global default mod file stayed unchanged. No saves, snapshots or view preferences were copied to the Deck.

The current Recent option preserves `getFullSaveDirectoryTable()` ordering; actual newest-first behavior needs in-game confirmation. Localized displayed dates are never lexically sorted.

Deck log follow-up: the 22:41 save on 17 October 2026 exposed an appearance lookup using slash-separated paths in the Windows build under Proton. The native lookup treated this as an incomplete folder, causing an `Ambiguous survivor` rejection and unavailable capture. Capture now uses the engine separator, and a regression check exercises both slash-separated capture and a Windows-style backslash capture matching browser folder keys. Expected fallback checks also verify that no explicit `error()` is raised. All eight scripts and Lua syntax checks pass. The corrected Deck runtime still needs a fresh launch and save to confirm capture in-game; old log entries are retained.

## Structure

`42/media/lua/client/SaveManager/Model.lua`: discovery, search/sort, availability, problem descriptions.

`Browser.lua`: centered two-pane save browser and input.

`ModScreen.lua`: smaller mod overlay, artwork, controls, and manager-only backdrop integration.

`ModSession.lua`: isolated draft, native dependency model, and save-specific apply operation.

`UI.lua`: explicit bounds/scrollbar layout, UTF-8-safe text clipping, and muted button styling.

`Integration.lua`: native Load replacement, default menu focus, and native action integration.

`Appearance.lua`: isolated native appearance capture, validation, descriptor construction, and reusable mannequin.

`AppearanceStore.lua`: bounded local snapshot persistence, single-player lifecycle events, and invalidation.

No replacement saving, backups, duplication, recovery, cloud sync, grouping, or Java components are included.

## Remaining MVP checks

1. Complete in-game mouse/controller testing of the edit, review, discard, and apply flow, plus returning from Steam's overlay.
2. Expose missing map names and relevant mod dependencies more clearly, including map order when conflicts exist.
3. Verify whether game-provided save ordering is genuinely newest-first before relabeling Recent or implementing a timestamp sort.

Backup/restore remains outside the MVP scope.

Individual single-player character deletion is not offered: the inspected Build 42.21.0 native APIs provide whole-save deletion and player selection, while the exposed database deletion helper targets network-player records. The debug option that deletes players.db removes the whole character database, so it is not a substitute for deleting one survivor.

## Planned work and validation order

The selected scope is: RPG-style character preview feasibility first; remembered browsing state; recently played shortcut; large-library responsiveness; dependency explanations; native preset integration; bulk mod changes; mod usage finder; and a reversible archive view. The first native preview is implemented under the active SaveManager modules. `prototypes/rpg/README.md` records the feasibility findings; temporary diagnostic UI is not shipped. The removed player-selection and new-character controls remain absent.

The initial vanilla-only restriction has been replaced at the user’s request by best-effort reconstruction and a remembered per-save thumbnail choice. Unknown items are omitted individually; unavailable captures and fatal reconstruction failures still use the thumbnail automatically.

After the selected features are implemented, perform a fresh code-only review of save writes/deletion, controller and keyboard focus, dependency/preset/bulk operations, metadata cache invalidation, archive/settings persistence, and appearance capture/fallback. Keep runtime validation separate from the code review.

Development copies: the working folder is already the Mac installation. Sync all completed project changes, including tests and prototypes, to the Steam Deck whenever it is reachable. The Deck uses Proton's Zomboid directory under `steamapps/compatdata/108600/pfx/drive_c/users/steamuser/Zomboid/mods/SaveManager`.
