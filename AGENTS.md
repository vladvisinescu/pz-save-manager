# Repository workflow

Commit and push working code after completing the change and passing the relevant checks.

## Steam Deck development

Use `./scripts/deploy-steamdeck.sh` after local validation for runtime changes.
Sync even while the game is running, verify checksums and remind the user to
restart Living World to load changes. Keep tests and documentation on the Mac.

The only development destination is the existing Save Manager installation at
`/home/deck/PZ-Instances/LivingWorld-42.23/UserHome/Zomboid/mods/SaveManager`.
Keep sync and stale file removal inside its `42/` and `common/` directories.
The mod ID is `PZSaveManager`. Leave active mod lists and saves unchanged.

The regular Steam game uses Workshop item `3862391218`. Never recreate a local
copy in the regular Proton prefix or write into the Workshop download. If the
Living World preflight fails, stop and report the problem. Do not launch the game.
