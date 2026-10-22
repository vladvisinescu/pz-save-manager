# Save Manager API 1.0.0

Client addons require `SaveManager_API` and check
`SaveManagerAPI.hasCapability("summaries.register")`. API version is independent
of mod version; getVersion returns it and getCapabilities returns a copy.
The registry imports no provider or gameplay module.

`registerSummaryProvider("Addon.summary", definition)` takes label (1–24 bytes),
schemaVersion (integer 1–65535), optional finite order (default 100, ±1,000,000),
and capture(player). IDs must be namespaced, max 80 bytes; duplicates and invalid
registrations fail with false/reason. Maximum eight providers. Registration is
session-local; unregisterSummaryProvider(id) removes future captures. Old saved
summaries remain historical even after provider removal/replacement.

A callback returns nil when not applicable, or `{text="One compact value"}`.
Only that single field is allowed, max 64 bytes, no control characters/metatable.
No engine objects, nested tables, executable code or arbitrary serialized values
are accepted. Metadata and text are copied. Errors and malformed/oversized results
omit only that provider and mark partial capture; nil is a normal omission.
Order then ID is deterministic. Callbacks must be fast, bounded, nonblocking and
must not mutate gameplay; they run once per successful OnPostSave in SP, after
primary-survivor identity validation. There is no background sampling.

## Historical persistence and menu

A separate `.summaries.txt` sidecar is stored beside Save Manager's existing
hashed appearance cache. It never changes world files, player databases or the
appearance/inventory formats. SMSUMMARIES1 has at most 49 lines / 8192 bytes,
eight rows, a maximum 1024-byte line, the complete folder/build/save date,
capture timestamp, primary survivor name and per-row ID/label/schema/order/text.
The unique living primary SQL ID must be 1, with matching saved name; disabled
Save Manager policy, ambiguous/deceased/changed survivors, folder/build/date
mismatch, bad format or malformed records reject the capture. Dates are only
an additional check (native precision can be a minute), never a live-state claim.

Session start and confirmed whole-save deletion invalidate summaries; writes
invalidate the four-entry decoded LRU. Mod changes clear decoded caches.
Failed/interrupted writes fall back to unavailable; file handles close on errors.
Playing without this mod cannot invalidate an old sidecar, matching existing
cache limitations. There is no native database inspection or inventory creation.

The menu displays plain captured label/text without resolving providers, imports,
callbacks or provider schemas. A producer schema version is provenance only:
the stored presentation contract is always label/text. Compatible old or unknown
producer versions display safely as historical text. Unknown container formats
are ignored; there is no speculative migration or execution of old code.

Rows say **Last save**. Up to three aggregate lines are displayed: if there are
more than three entries or a partial capture, the first two values plus a
more/partial count are shown. Remaining stored entries are omitted from this
compact display. Text uses existing width-aware clipping; selection/resize
controls cache layout and preserve controller navigation and native load,
Manage Mods and Delete behavior. No recurring file reads or provider calls run
while rendering. Missing providers do not affect compatible captures.

See examples/SaveSummaryExample for an optional Camper Van UI consumer. It uses
only the camper public API during capture and has no hard camper dependency.
Install its 42/ addon beside PZSaveManager; play/save with the addon and camper
provider enabled to capture a value, then disable the provider in the main-menu
mod set to check historical display.

Host tests cover errors, malformed/oversized/partial payloads, missing providers,
unknown container/producer versions, copies, identity and native separator checks,
failed reads/writes, session/deletion invalidation, bounds and 1280×800 metadata
containment. Native successful-save/restart/browser, save deletion, disabled/missing
provider and mouse/controller acceptance remain pending. No new native runtime
result or game launch is claimed.
