# Main-menu Mods: first replacement validation

Date: 4 November 2026. This validates the shared global editor and native fallback, not full vanilla feature parity within our UI.

## Environment

- Native macOS Project Zomboid 42.21.0, revision `4a0e9546ec`, windowed 1280×800 with the existing larger-font setting (`fontSize=6`).
- Dedicated app: `/private/tmp/savemanager-global-mods-20261104/PZ Global Mods.app`, cloned from the native PZ Testing app with a unique bundle ID.
- Dedicated cache: `/private/tmp/savemanager-global-mods-20261104/UserData`, `-nosteam`, Steam integration disabled, no Java agent or bridge connection. The existing bridge reported disconnected/unready and was not modified.
- Initial cache had no saves. Enabled only `PZSaveManager`; four tiny local fixtures supplied a requirement, dependent addon, conflicting mod and unavailable dependency chain.
- After the no-save checks, copied a previously disposable fixture world into `Sandbox/SM_GlobalIsolation`. No gameplay world was loaded. Personal saves and other instances were not used.
- All four changed runtime Lua modules matched repository bytes. The test app was closed through its native Quit confirmation after validation.

## Native results

| Check | Observed result |
| --- | --- |
| Main menu without saves | Load was absent; Mods opened our global editor in All mods. |
| Dependency-aware draft | Enabling Test Addon also staged Test Core. Global defaults and shared library stayed byte-identical before Apply. |
| Discard | Escape returned to the menu; reopening restored the original enabled set with zero pending changes. |
| Vanilla fallback | V opened native help/Select Mods. Back returned to the menu; Mods reopened our editor. The fallback button was disabled for a dirty draft. |
| Shared preset in global mode | Loaded Core preset into the draft, reviewed its pending enable, then applied. |
| Global persistence/reload | Default file contained Save Manager and Test Core. Native Reloading Lua appeared; reopening showed both enabled and zero pending changes. |
| Global versus save/library isolation | Global Apply left the disposable world's mod file and shared preset library byte-identical. |
| Disable Save Manager itself | Toggled Save Manager off and applied. After native Lua reload, main-menu Mods opened vanilla with Save Manager disabled. |
| Recovery | Enabled Save Manager in vanilla and accepted. After reload, main-menu Mods opened our UI again. |
| Per-save independence | Load → Manage Mods initially contained only Save Manager, despite Test Core being globally enabled. Loading Addon preset and applying wrote Save Manager, Test Core and Test Addon to this world only. Defaults and shared library stayed byte-identical. |

The shared preset library hash before/after both isolated Apply paths was `767a5399104a63bafcff49beae711babc42f503e69ba8b2e45882b2414034450`. The disposable save's initial hash was `cfa505fe5645871c6366452200a1bb7edf3ee87a38263d852aacddfa19916358` and stayed unchanged through global Apply. Baselines are recorded in the test root's `baseline.json`, `apply-baseline.json` and `save-apply-baseline.json`. Opening/accepting vanilla can rewrite its own favourites records; these checks bracket our Apply paths separately.

No SaveManager Lua exception or fallback error appeared in the run's `console.txt`. The log does contain native font-texture and fluid-container diagnostics; this is not a claim of an error-free game log.

## Automated checks

`bash scripts/validate.sh` passed after the final runtime change: Lua syntax, all Lua specs and Python asset checks. `git diff --check` passed.

Added coverage for global/save draft-slot separation, no-save entry, global persistence and reset decisions, candidate cleanup, order-only dirty state, in-memory restoration after failed writes/copies, self-disable, modal/dirty fallback guards, native fallback on editor-construction failure, keyboard priority, controller navigation links and header containment at 1024×768, 1280×800 and 1920×1080. Existing save-only writer and preset tests also passed.

## Remaining boundaries

- Hardware controller navigation, Steam Deck, Steam overlay, cold process restart after Apply, full mod packs and map conflicts/order persistence were not exercised in this run. Runtime persistence was verified across native Lua resets and by reading the written files.
- Manual order/map priority, favourites, additional native filters, full metadata and help remain in Vanilla Mods. This pass verifies access to that screen, not all of those native features.
- Native persistence provides no atomic disk replacement guarantee. Failure tests verify draft retention and in-memory restoration, not recovery from a partially written disk file.
- OS clipboard round-trip acceptance remains pending from the preset work.

## Visual evidence

Actual native screenshots are saved under `/Users/visinescu/.codex/visualizations/2026/11/04/01a1a804-fb8f-7d03-b8a7-eb244c1e3f29/`:

- `main-menu-mods-no-saves.jpg`
- `main-menu-mods-global.jpg`
- `main-menu-mods-vanilla-fallback.jpg`
- `main-menu-mods-self-disabled.jpg`
