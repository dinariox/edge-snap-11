#!/usr/bin/env bash
# Install or update Edge Snap 11 without cloning the repo:
#   curl -fsSL https://raw.githubusercontent.com/dinariox/edge-snap-11/main/setup.sh | bash
# Downloads the current main branch into a temp folder and runs install.sh from there.
set -euo pipefail

repo="dinariox/edge-snap-11"
ref="${EDGE_SNAP_REF:-main}"

for cmd in curl tar kpackagetool6 kwriteconfig6 qdbus6; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Edge Snap 11 setup: '$cmd' is required but not installed." >&2
        exit 1
    fi
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Downloading Edge Snap 11 ($ref)…"
curl -fsSL "https://github.com/$repo/archive/refs/heads/$ref.tar.gz" | tar -xz -C "$tmp" --strip-components=1

bash "$tmp/install.sh"
