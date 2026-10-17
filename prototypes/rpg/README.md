# RPG character preview feasibility

Status: the first native primary-survivor preview is implemented in `42/media/lua/client/SaveManager/Appearance.lua` and `AppearanceStore.lua`. This folder contains the development record, not an autoloaded prototype. No diagnostic screen ships with the mod.

## Installed Build 42.21.0 findings

- `getSaveInfo(folder)` exposes SQL ID, name and alive/dead status, without clothing or a survivor descriptor.
- `IsoPlayer.getAllSavedPlayers()` constructs saved players against the current world cell. It is excluded from arbitrary-save previews.
- Native HumanVisual and ItemVisual Last Stand strings can capture basic appearance from an already loaded survivor and reconstruct an isolated `SurvivorDesc.new(false)`. They are not full serializers for scars, dirt, blood, injuries or attached gear.
- A raw `ISUI3DModel` rendered after gameplay but was blank in an initial cold-start experiment. The full native `CharacterCreationAvatar` component rendered the same snapshot after a cold launch in the diagnostic lab. The browser therefore uses that native component, retaining its rotation buttons and removing animation selection.
- UI3DModel registers an engine outfit listener. One component is reused for the browser lifetime; selection does not allocate a new renderer each time.
- `ClothingItem:isReady()` is exposed and used. Body Model internals are not exposed to Lua. There is no usable public renderer-ready/completed signal, and private reflection is excluded. Successful setup alone cannot prove every future frame renders.
- Native save dates have minute precision. They reject some stale snapshots but cannot certify freshness or world identity. The UI explicitly labels a historical **Last captured outfit**.

Sources inspected locally: `OptionScreens/CharacterCreationAvatar.lua`, `ISUI/ISUI3DModel.lua`, `LastStand/LastStandSetup.lua`, `OptionScreens/LoadGameScreen.lua`, and relevant classes in `projectzomboid.jar` (`LuaManager.GlobalObject`, `PlayerDB`, `SurvivorDesc`, `HumanVisual`, `ItemVisual`, `AnimatedModel`, `UI3DModel`, `Core`). No Java components were added or changed.

## Implemented contract

`capture(player, folder, loadedIDs)` copies appearance from an already loaded living survivor. `validate` checks folder, fields, and a unique living primary name/SQL ID. `descriptor` reconstructs installed, ready clothing individually, skipping unknown or failing items. `widget(..., existing)` creates or updates the native component; nil means use the thumbnail.

At the user’s request, the initial vanilla-only safety gate has been replaced by best-effort previews with an explicit **Use thumbnail / Use character** switch. Clothing mods no longer block the whole preview. Native factories handle installed mod item scripts; missing scripts are checked before construction. Handheld and attached props are omitted. Base body/model changes made by other mods are still part of the loaded renderer; Lua cannot isolate them. The UI labels the result **Best-effort outfit** and supports a manual fallback.

The store writes only generated filenames under the native Lua cache. The full folder inside each packet prevents cross-save hash collisions. Counts, line lengths, total size, protocol, full game build, folder and metadata date are checked before reconstruction. Reader/writer errors are contained and handles closed. Session start invalidates old appearance; post-save captures and writes. Old saves require an actual gameplay session. Disabled-mod sessions cannot invalidate a cache, so captures must never be represented as a current view of the unopened database.

A separate three-line preference file binds a character/thumbnail choice to the full save folder. It survives capture invalidation and is local to each device. Invalid preferences default to character mode; writes happen only on an explicit switch and failures are reported.

## Runtime evidence

The first vanilla experiment matched distinctive hair, beard, shirt, jeans and shoes. Native Play loaded that world, post-save capture persisted its appearance, and the normal browser displayed it even after a full restart. Rotation and empty-search hiding/restoration worked. The raw-widget cold-start failure was avoided by using the complete native avatar component.

The best-effort revision adds simulated checks for modded captures, missing/not-ready clothing omission, duplicate-location handling, constructor fallback, component reuse, per-world preferences, malformed/cross-world preferences, partial writes, invalidation, and layouts at Deck resolutions. Runtime evidence for this revision is recorded in the root README.

Feasibility: a historical primary-character mannequin is viable through clean Lua and native components. Full multi-survivor selection and exact reproduction of arbitrary modded equipment remain separate work.
