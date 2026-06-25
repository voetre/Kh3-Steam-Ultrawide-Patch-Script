#!/usr/bin/env bash
set -euo pipefail

# KH3 Ultrawide Patcher - Linux/macOS
# Patches KINGDOM HEARTS III.exe for custom aspect ratio
# Usage: ./patch-kh3-uw.sh <WIDTH> <HEIGHT>
#   e.g. ./patch-kh3-uw.sh 3440 1440  ->  21:9 (2.388888...)
#   ./patch-kh3-uw.sh -r             ->  Restore from backup

readonly EXE="KINGDOM HEARTS III.exe"
readonly BACKUP="${EXE}.backup"
readonly EXPECTED_HASH="f53c398936560d543f2aa8e6283733572fdf8ad7c14e03459c12e039cb1bd0bc"

readonly AR_OFFSETS=(0xEBA52B 0x3FA1D5B 0x65675C8 0x3FA3212)

die() { echo "Error: $*" >&2; exit 1; }

# --- Revert mode ---
if [[ "${1:-}" == "--revert" || "${1:-}" == "-r" ]]; then
    [[ -f "$BACKUP" ]] || die "Backup not found: $BACKUP"
    echo "Restoring $EXE from $BACKUP..."
    cp "$BACKUP" "$EXE"
    echo "Done! $EXE has been reverted to its original state."
    exit 0
fi

[[ $# -eq 2 ]] || die "Usage: $0 <WIDTH> <HEIGHT>"
WIDTH=$1
HEIGHT=$2

[[ "$WIDTH" -gt 0 && "$HEIGHT" -gt 0 ]] || die "Width and height must be positive integers"
RATIO=$(python3 -c "print($WIDTH / $HEIGHT)")
echo "Aspect ratio: $WIDTH/$HEIGHT = $RATIO"

[[ -f "$EXE" ]] || die "$EXE not found in current directory"

echo "Verifying $EXE against known hash..."
COMPUTED_HASH=$(sha256sum "$EXE" | cut -d' ' -f1)
if [[ "$COMPUTED_HASH" != "$EXPECTED_HASH" ]]; then
    echo "Warning: $EXE hash does not match the expected backup hash."
    echo "  Expected: $EXPECTED_HASH"
    echo "  Got:      $COMPUTED_HASH"
    echo "This binary may already be patched or is a different version."
    read -rp "Continue anyway? [y/N] " yn
    [[ "$yn" =~ ^[Yy] ]] || exit 1
fi

if [[ ! -f "$BACKUP" ]]; then
    echo "Creating backup: $BACKUP"
    cp "$EXE" "$BACKUP"
fi

RATIO_HEX=$(python3 -c "
import struct
print(struct.pack('<f', $RATIO).hex())
")

echo "Patching aspect ratio ($RATIO -> bytes: $RATIO_HEX)..."
for off in "${AR_OFFSETS[@]}"; do
    current=$(python3 -c "
import struct
with open('$EXE', 'rb') as f:
    f.seek($off)
    print(struct.unpack('<f', f.read(4))[0])
")
    echo "  Offset 0x$(printf '%X' $off): $current -> $RATIO"
    python3 -c "
import struct
with open('$EXE', 'r+b') as f:
    f.seek($off)
    f.write(struct.pack('<f', $RATIO))
"
done

echo "Done! All patches applied successfully."
