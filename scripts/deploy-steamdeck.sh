#!/usr/bin/env bash
set -euo pipefail

# The regular Steam game uses Workshop item 3862391218. Never fall back to its prefix.
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DECK_HOST="${SAVE_MANAGER_DECK_HOST:-steamdeck}"
INSTANCE=/home/deck/PZ-Instances/LivingWorld-42.23
MODS="$INSTANCE/UserHome/Zomboid/mods"
DEST="$MODS/SaveManager"
SSH_OPTIONS=(-o BatchMode=yes -o ConnectTimeout=10)
PAYLOADS=(42)
# A fresh checkout has no common/ until the first shared file is added.
if [[ -d "$ROOT/common" ]]; then PAYLOADS+=(common); fi

grep -Fqx 'id=PZSaveManager' "$ROOT/42/mod.info"
for part in "${PAYLOADS[@]}"; do
    test -d "$ROOT/$part" && test ! -L "$ROOT/$part" || exit 1
done

# Check every destination before the first transfer with --delete.
echo "[SaveManager] Checking $DECK_HOST:$DEST"
ssh "${SSH_OPTIONS[@]}" "$DECK_HOST" bash -s -- "$INSTANCE" "$DEST" "${PAYLOADS[@]}" <<'REMOTE'
set -eu
instance=$1
dest=$2
shift 2
defaults="$instance/UserHome/Zomboid/mods/default.txt"
test -f "$instance/launch-living-world"
test -f "$defaults"
test ! -L "$defaults"
grep -Eq '^[[:space:]]*mod[[:space:]]*=[[:space:]]*PZSaveManager,[[:space:]]*$' "$defaults"
for part in "$@"; do
    if [[ "$(cd "$dest/$part" && pwd -P)" != "$dest/$part" ]]; then
        echo "Missing or redirected Living World directory: $dest/$part" >&2
        exit 1
    fi
done
test ! -L "$dest/42/mod.info"
grep -Fqx 'id=PZSaveManager' "$dest/42/mod.info"
REMOTE

for part in "${PAYLOADS[@]}"; do
    args=(--delete --exclude=.DS_Store --exclude='._*' -e "ssh ${SSH_OPTIONS[*]}" "$ROOT/$part/" "$DECK_HOST:$DEST/$part/")
    rsync -ac "${args[@]}"
    differences=$(rsync -acni "${args[@]}")
    if [[ -n "$differences" ]]; then
        printf '[SaveManager] Checksum verification failed for %s/\n%s\n' "$part" "$differences" >&2
        exit 1
    fi
    echo "[SaveManager] Living World $part/ matches by checksum."
done
