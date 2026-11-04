# Main-menu Mods replacement

Source audit and first implementation: 4 November 2026. The main-menu Mods entry now opens our global editor. Advanced features remain reachable through its **Vanilla Mods** button; this is not full feature parity within our UI.

## Recommendation

Save Manager's mod editor now serves as the main-menu Mods interface with an explicit global editing session. Everyday browsing, presets, independent global persistence and native Lua reload behavior are implemented. Manual ordering and the additional browsing controls below remain in vanilla for this first pass.

Keep the current per-save session independent. A main-menu Apply must update the default mod configuration; a save Apply must continue to update only the selected world's `mods.txt`.

## Feature comparison

| Capability | Current Save Manager | Work for replacement |
| --- | --- | --- |
| Installed mod list, name/ID search, toggles | Present | Implemented: All mods is the global default. |
| Dependency activation and disabling dependents | Uses vanilla `ModSelector.Model` | Reuse the same model with a separate global draft. |
| Missing saved IDs and unavailable mods | Present, including explicit removal | Retain this behavior; inspect native cleanup before global writes. |
| Presets and clipboard sharing | Shared vanilla library; full CRUD | Reuse the existing panel. |
| Poster/icon and Workshop page | Present | Keep these; add the metadata listed below. |
| Pending-change review and discard | Present | Implemented globally, including order-only dirty detection. |
| New-mod tracking | Present | Reuse the installation's existing history. |
| Global defaults and Lua reset | Independent global and save writers | Implemented with native default persistence and reset decisions. |
| Manual mod load order | Not exposed | Add an order panel using native dependency correction. |
| Map conflicts and map priority | Existing save priorities are preserved; no editor | Expose conflict details and order controls. |
| Favourites | Preserved in the shared file; no editing/filter UI | Add a favourite toggle and favourites filter without overwriting presets. |
| Category, enabled-only, Workshop-ID search | Current filters differ; search covers name/ID only | Add these controls to the mod browser. The preset library remains search-free. |
| Full mod details | Name, image, state and required IDs | Add description, version, author, links, source/path, supported game version and declared conflicts in a scrollable details panel. |
| Native help | Available through Vanilla Mods | Retained in native fallback. |

The installed model also contains unsupported-mod visibility handling. Audit the installed UI's actual wiring before promising this control; do not bypass availability/version checks.

## Original implementation sequence and current status

Steps 1, 2 and 4 are implemented. The global editor belongs directly to MainScreen, uses independent ActiveMods draft slots, and bypasses save discovery. Creation/open exceptions fall back to the captured native handler. Switching to vanilla is blocked while the draft is dirty or a modal is open. Step 3 remains delegated to the native screen. Step 5 has automated coverage and focused Mac runtime evidence in [the validation record](global-mods-native-validation-20261104.md); hardware/controller and map-order acceptance remain outstanding.

1. **Separate editor ownership from the save browser.** Give the editor an explicit caller/return target and session type. Use one shared editor and preset panel, with save/global sessions providing their own starting state and persistence. The global editor must work when there are no saves.
2. **Implement the global session.** Snapshot `ActiveMods.getById("default")` into a working draft. Discard restores the original without writes. Apply uses the native default persistence path (`saveModsFile`), synchronizes `currentGame` as vanilla does, and follows `ActiveMods.requiresResetLua` / `getCore():ResetLua("default", "modsChanged")`. Preserve native reset/menu lifecycle behavior rather than borrowing the existing world's writer.
3. **Close the functional gaps.** Add favourites, browsing filters, detailed metadata, mod load order and map priority. Use the native model's dependency and map conflict methods. Native order dialogs refer directly to `ModSelector.instance`; reuse requires adapting ownership/return routing rather than opening them unchanged against our draft.
4. **Replace only the main-menu entry.** Intercept `internal == "MODS"` in `Integration.lua`. Leave new-game, existing native save and server-settings call sites alone. Retain a reachable vanilla fallback. Preserve native `ModSelector` classes for other mods and game flows.
5. **Validate before calling it a replacement.** Check global Apply/restart, discard, self-disable, no-save startup, mod/map order persistence, dependency/conflict behavior, vanilla preset/favourite interoperability, resolution/font changes and controller focus. Separately verify that per-save Apply never changes defaults.

## Acceptance boundaries

Global editing can disable Save Manager itself. Native testing in a disposable cache confirmed that Apply/Lua reset restores vanilla, and re-enabling Save Manager in vanilla restores our UI.

Presets store membership, not custom mod or map order. Add order controls as separate session state. Membership-only change counts are insufficient to detect an order-only change.

Native persistence writes the default mod file directly, as vanilla does. Exceptions or explicit failure results restore both in-memory configurations and retain the draft; the native API does not provide atomic disk replacement or an on-disk rollback guarantee.

## Source basis

The audit used the installed game's `Contents/Java/media/lua/client/OptionScreens/MainScreen.lua` and `OptionScreens/ModSelector/` source under the Steam Project Zomboid app, specifically:

- `MainScreen.lua`, main-menu `MODS` dispatch.
- `ModSelector.lua`, native accept/back/help and ordering dialog ownership.
- `ModSelectorModel.lua`, global/save/new-game/server contexts, favourites/presets, filters, dependencies, ordering, persistence and reset handling.
- `ModListPanel.lua` and `ModInfoPanel.lua`, browsing controls and metadata fields.

Compared with `Integration.lua`, `ModScreen.lua`, `ModSession.lua`, `ModPresets.lua` and `PresetScreen.lua` in this repository. Source findings and runtime evidence are recorded separately in the validation record.
