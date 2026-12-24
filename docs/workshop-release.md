# Save Manager Workshop release

[Workshop item 3862391218](https://steamcommunity.com/sharedfiles/filedetails/?id=3862391218) is public. On 24 December 2026, Vlad confirmed the Steam Deck playtest and approved publication. The release retained the tested files, cover and gallery. The signed-out page showed the updated compatibility line and the Subscribe button.

## Mac audit on 42.23.0 (bda9fe80f6)

- All 29 existing test files passed with the new regression checks. Automated checks include controller routing, draft isolation, failure handling and the 1280×800 layout.
- Save Manager and Vanilla Mods now use the same preset file on 42.23. A native test wrote a preset from each editor, read both after a restart and preserved the favourite. Older builds retain the legacy path. The fix does not merge presets already written to private storage.
- On disposable worlds, applying one save's draft preserved its missing mod and custom map order. The other world's mod list and global defaults matched their original checksums. Cancelling a draft and applying global changes left all three worlds’ mod lists unchanged.
- The Load and Continue activation prompts both cancelled cleanly. The deletion check cancelled once, then confirmed deletion of a disposable duplicate after the selection changed. Only the originally confirmed duplicate disappeared.
- The browser showed the new survivor after saving and restarting. The 3D model stopped drawing while the mod editor covered it. The game still logs legacy storage calls for private caches. No Save Manager Lua exception appeared in the successful runs.
- At 1600×1000, both vanilla and Save Manager took 11.999 seconds for 720 menu frames when switching between three thumbnail saves. Maximum gaps between UI callbacks were 22 and 19 ms respectively. Resident memory late in these runs was about 3.11 and 3.27 GiB. A separate four-save run including a 3D preview took 11.999 seconds with a 25 ms maximum gap. These short checks do not establish long-session memory stability.

## Distribution checks

The game validated the staged package and created the Hidden ID. Steamworks completed the upload under that ID after the in-game transfer stalled. The owner query returned private visibility, the title, a preview and three gallery images. Steam delivered all 38 runtime files identically to Mac and Deck. On Mac, the subscription alone loaded the browser and the Rosewood world and saved the character again on exit.

The [cover](../workshop/preview.png) is an AI-assisted design based on the actual test survivor. The gallery contains game captures of the [browser](../workshop/gallery/01-saves.png), [draft review](../workshop/gallery/02-review.png) and [presets](../workshop/gallery/03-presets.png). The editor screenshots use test presets and local mod metadata.

To reproduce the package, run `python3 scripts/stage-workshop.py /path/to/Workshop` with a fresh destination. The script copies tracked runtime paths from the working tree, verifies the copies and checks the public visibility and existing item ID. It refuses to overwrite a staged item. Keep gallery images outside Contents. Staging does not upload anything.

## Steam Deck acceptance and retest steps

The Deck log confirmed that Build 42.23.0 loaded Save Manager from the Workshop download. After the playtest, the regular Steam entry returned to its original blank launch options. The isolated test world remains available for future checks.

1. Use the regular Steam entry for Project Zomboid under Proton. Temporarily append `-cachedir=C:/SMTest` to its launch options. Preserve any previous options. Avoid running two cachedir options at once.
2. Restart and choose Load. The test profile should show only Doyle Tiller in Rosewood. Stop if your normal saves appear. This profile has a separate world and no local mod directory for Save Manager.
3. Search for Doyle with the on-screen keyboard. Open Manage Mods and Presets, then back out with the controller. Check that focus returns and no changes were applied.
4. Play Rosewood, pick up a supported item such as a weapon, then quit normally. Restart with the same option and check the character, equipment and controls at 1280×800. The first run may show a thumbnail until a local save captures the outfit.
5. Restore the original launch options after testing. Record any issues before deciding on publication.

Windows, long sessions and large mod packs remain unverified.
