# Preset panel validation — 4 November 2026

## Environment

Native macOS Project Zomboid 42.21.0 (`4a0e9546ec`), using a private APFS app copy and cache at `/private/tmp/savemanager-presets-20261104`. The single `SM_PresetValidation` world was copied from the explicitly disposable `PZDevBridge_FixtureSmoke` fixture. No personal saves, global user settings or other game instances were changed. No world was loaded; this run exercised main-menu save-mod editing.

The installed bridge was discovered read-only and was disconnected. It was not prepared, launched or modified. The native UI test used its own cache and no bridge adapter/agent.

Final `PresetScreen.lua` SHA-256:

`d6cec0765b5ebb1cc82e4580264bc5f8a5be0fe5e7b80a2772c57fbdeaa5acb8`

The final focus correction was staged and loaded through vanilla's Lua reset, then checked again natively.

## Results

| Check | Evidence/result |
| --- | --- |
| Preset library and contents | Native two-pane UI shows counts, readable names/IDs and separate missing/unavailable totals. |
| Missing/unavailable distinction | Five-ID fixture displays one missing ID and one installed-but-unavailable mod, both before available rows. |
| Shared native library | Vanilla loaded the fixture library and rewrote it on Accept. Save Manager read those records, created `UI Native Draft`, and vanilla subsequently displayed that new preset. |
| Draft isolation/discard | Loading Example collection opened the existing Pending changes view. Discard left save mods, global defaults and library byte-identical to the captured baseline. |
| Library actions | Saved a draft; opened and cancelled overwrite confirmation; imported a typed native-format record; confirmed deletion of that newly imported test preset. These actions preserved favourites and unrelated presets without changing save/default mods. |
| Save-only Apply | Core only produced one pending enable. Apply wrote Save Manager + Test Core to this save, with global defaults still byte-identical to baseline. |
| Persistence | Normal quit/restart retained the saved library entry and applied save configuration. |
| Keyboard/mouse | M/P open the editor/presets; Tab enters contents; Down moves the preview selection; mouse wheel scrolls a 100-ID preview. Closing a name dialog returns keyboard navigation to the preset list. Escape returns through each panel. |
| Layout | Actual game content at 1280×800; native resize to a 1024-pixel-wide window kept lists and both action rows contained. Retina screenshots include window chrome and have twice the logical pixel dimensions. |
| Final lifecycle | The disposable Test Core mod was subsequently enabled in this cache's native global screen solely to trigger the final Lua reset. This is separate from the save-only Apply isolation assertion above. Game exited normally. |

The Copy action displayed its success message, but neither automated macOS paste shortcut produced a record in the game text field. This does not establish an export defect or a successful OS clipboard round trip. Import was verified with typed text; actual cross-app clipboard acceptance remains open.

Full `bash scripts/validate.sh` passed after the final code change, including syntax checks, Lua specifications and Python asset checks. Preset regression coverage includes 101 library entries / 103 preview entries, cached preview reuse, input isolation, dependency/conflict handling and controller navigation. Automated layout coverage includes 1024×768, 1280×800 and 1920×1080 with normal/larger font measurements.

## Evidence and remaining acceptance

Native screenshots are preserved in the task artifact directory under `~/.codex/visualizations/2026/11/04/01a1a804-fb8f-7d03-b8a7-eb244c1e3f29/`:

- `savemanager-presets-native-1280x800.png`
- `savemanager-presets-native-narrow.png`
- `savemanager-presets-long-preview.png`
- `vanilla-shared-presets.png`

The disposable cache retains `baseline.json`, `native-run1-console.txt`, `console.txt` and `source-sha256.txt` for local review. These local artifacts are not shipped in the mod.

Physical controller/Steam Deck input, OS clipboard transfer and native font/display variants beyond this session are still unverified. Automated controller routing and layout checks are not hardware acceptance. Main-menu Mods replacement was researched only and remains a separate proposal.
