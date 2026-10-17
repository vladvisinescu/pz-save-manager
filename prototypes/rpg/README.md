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

At the user’s request, the initial vanilla-only safety gate has been replaced by best-effort previews with automatic 3D model preference and thumbnail fallback. Clothing mods no longer block the whole preview. Native factories handle installed mod item scripts; missing scripts are checked before construction. Handheld and attached props are omitted. Base body/model changes made by other mods are still part of the loaded renderer; Lua cannot isolate them. The outfit caption and manual toggle have been removed. Backpacks restore through their native `CanBeEquipped` slot.

The store writes only generated filenames under the native Lua cache. The full folder inside each packet prevents cross-save hash collisions. Counts, line lengths, total size, protocol, full game build, folder and metadata date are checked before reconstruction. Reader/writer errors are contained and handles closed. Session start invalidates old appearance; post-save captures and writes. Old saves require an actual gameplay session. Disabled-mod sessions cannot invalidate a cache, so captures must never be represented as a current view of the unopened database.

Legacy character/thumbnail preference files are ignored. The browser always tries the native character preview first.

## Runtime evidence

The first vanilla experiment matched distinctive hair, beard, shirt, jeans and shoes. Native Play loaded that world, post-save capture persisted its appearance, and the normal browser displayed it even after a full restart. Rotation and empty-search hiding/restoration worked. The raw-widget cold-start failure was avoided by using the complete native avatar component.

The best-effort revision adds simulated checks for modded captures, missing/not-ready clothing omission, duplicate-location handling, constructor fallback, component reuse, backpack slots, automatic fallback, partial writes, invalidation, and layouts at Deck resolutions. Runtime evidence for this revision is recorded in the root README.

Feasibility: a historical primary-character mannequin is viable through clean Lua and native components. Full multi-survivor selection and exact reproduction of arbitrary modded equipment remain separate work.

## Lua-only held-weapon experiment

`held-weapon-prototype/` now contains only a compatibility shim. The experiment’s hand attachment and rifle pose are integrated into the main mod; duplicate proxy assets, wrappers and tests were removed.

## Random looping animation fallback — 18 October 2026

Historical feasibility research. The selected relaxed idle implementation is described under Integrated preview revision below.

The current native avatar can play animations through exposed `ISUI3DModel:setAnimSetName`, `setState`, `setVariable` and `reportEvent` calls. Its built-in animation selector already drives idle/walk/run through events. `UI3DModel:setDoRandomExtAnimations(true)` enables occasional random one-shot gestures; this is not the requested behavior of picking one animation and looping it. Save Manager currently disables that random-extension mode.

The installed game supplies `Bob_EmoteWaveHi`, `Bob_EmoteWaveHi02`, `Bob_EmoteClap`, `Bob_EmoteClap02`, `Bob_EmoteSalute_Casual`, `Bob_EmoteSalute_Formal` and several idle/stretch clips. Native `player/emote` nodes prove these clip names. No dance-named animation assets or nodes were found in the installed game. A dance should not be promised without checking a separate animation pack or authoring a compatible clip.

Mac runtime testing confirmed a looping clapping node inside the existing `player-avatar/idle` animation set, selected by a preview-specific variable. A separate mod-defined action group failed because this engine loads action groups directly from its installed media path. Retain the native action group and add uniquely named conditional preview nodes that reference the existing clips. Each node would explicitly set `m_Looped=true` and select through a preview-specific variable. Lua would pick one value when a save becomes selected, then leave it unchanged while it is displayed. Rotation, resizing and repainting would not pick again. The existing descriptor still supplies the outfit and backpack. No UI controls or Java changes are needed. The custom set should contain no gameplay sound/timed-action events, prop requirements, weapon handling or global overrides of the player's animations. A failed setup should retain the normal idle mannequin.

Prefer genuinely cyclic, stationary clips such as clapping/idle gestures. Waves and salutes can be looped mechanically but may jump at the boundary and need visual review. Walk/run are already supported by the native avatar, but framing and root movement need checking before inclusion. Custom dances require animation-authoring work (a compatible skeleton/rig and exported animation assets, e.g. from Blender); Lua selects and loops them but does not itself create skeletal motion.

Sources inspected locally: `media/lua/client/OptionScreens/CharacterCreationAvatar.lua`, `ISUI/ISUI3DModel.lua`, `media/AnimSets/player-avatar/{idle,ext}`, `media/actiongroups/player-avatar/actionGroup.xml`, and `media/AnimSets/player/emote/{wavehi,clap,clap02,salutecasual,saluteformal,default,looped}.xml`. Installed engine bytecode confirms the exposed setter and random-extension paths. The male clapping preview rendered in the real Save Manager browser during Mac testing. Exact loop seams, other gestures and female animation compatibility still need review. Temporary test hooks and labels were removed after testing; screenshots were kept only in the session’s temporary files.

## Integrated preview revision

AK-74 proxy registration and attachment now ship in the main mod (`PreviewEquipment.lua`, registered hidden clothing asset, hand bone). The old add-on defers to the main implementation. `PreviewMotion.lua` selects a relaxed idle once per displayed save, or the rifle loop when the supported weapon is attached. Three new `.x` relaxed clips use the native rig and initial idle pose with authored cyclic spine/head quaternion offsets, fixed lower-body tracks and matching start/end poses. Their export invariants are checked by `tests/preview_assets_spec.py`; actual engine playback and visual polish are pending Deck testing. Earlier clap/wave/salute research does not describe the selected shipping motion.

Queued research after Deck test handoff: confident aimed-gun pose, preferably walking; static/background image alternatives; live 3D scene feasibility only. Installed `player/strafe/strafeRifle.xml` references `Bob_IdleAimRifle` and `Bob_WalkAimRifle`. `CharacterCreationAvatar:prerender` draws a flat background image behind the model. `ISUI3DScene` and the native attachment/tile editors expose character and prop scene APIs, but saved appearance transfer, depth, lighting, asset loading and Deck cost require investigation before considering a replacement scene. No live scene is implemented.

## Background and aimed-walk research — after Deck test handoff

The current `CharacterCreationAvatar:prerender` draws `media/ui/avatarBackgroundWhite.png` tinted grey before its child `ISUI3DModel`. A custom texture can replace that draw without changing the character renderer. The browser already holds the selected save thumbnail, so it could also supply that texture as a darkened backdrop. Cover-cropping would avoid stretching; the image needs to remain visually quiet at Deck resolution. A pre-blurred custom asset is straightforward; no runtime blur/shader API has been established. Layered images or slow parallax could add movement without a live 3D scene. These are researched options, not implemented backgrounds.

A world-free 3D prop scene is technically plausible through `Vehicles/ISUI/ISUI3DScene.lua`. The installed attachment and tile editors create characters and model props with `createCharacter`/`createModel`, set animation clips, camera views, transforms and visibility, and control character depth clearing. These APIs operate on a separate editor scene; they do not require opening a saved world. However, the inspected `UI3DScene.fromLua*` command set has no direct `setSurvivorDesc`/saved-outfit transfer command. Replacing the proven avatar would therefore need a verified appearance-transfer path first. A prop scene behind the existing avatar would use separate cameras/renderers and would not automatically provide shared depth, lighting or shadows. Real saved-map scenery is a different, substantially larger problem and is outside scope. CPU/GPU cost on Deck has not been measured. Keep live 3D backgrounds research-only.

The installed `player/strafe/strafeRifle.xml` names `Bob_IdleAimRifle`, `Bob_WalkAimRifle`, reverse and strafe variants. Both primary forward clips exist under `media/anims_X/Bob/`. A confident aimed stance can reuse the first; walking while pointing can reuse the second in a preview-specific looping node. Before shipping it, check in-place/root-motion behavior, barrel/hand alignment, long-gun clipping and outfit overlap. Keep this as the next planned pose; the current supported-weapon preview still uses the tested rifle-holding idle. No Java changes are required for selecting these native clips.

Sources: installed `OptionScreens/CharacterCreationAvatar.lua`, `DebugUIs/AttachmentEditorUI.lua`, `DebugUIs/TileGeometryEditor/TileGeometryEditor.lua`, `Vehicles/ISUI/ISUI3DScene.lua`, `player/strafe/strafeRifle.xml`, and inspected `UI3DScene.fromLua*`/`SceneCharacter` bytecode. Findings are code/asset research, not a runtime background prototype.
